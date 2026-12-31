-- Made by lua/commands/from_manuals/write_lua.lua from 169 sources, git.1 to git-write-tree.1. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfGit = { is = "git", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGit)
		return { is = "git", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGit)
		return made({ words.checked_text(value) }, {})
	end
	function command.version()
		--: returns(OfGit)
		return made({ "--version" }, {})
	end
	function command.help()
		--: returns(OfGit)
		return made({ "--help" }, {})
	end
	function command.version_()
		--: returns(OfGit)
		return made({ "--version" }, {})
	end
	function command.help_()
		--: returns(OfGit)
		return made({ "--help" }, {})
	end
	function command.C(value)
		--: is(value, Place)
		--: returns(OfGit)
		return made({ "-C", value.path }, { value })
	end
	function command.c(value)
		--: is(value, String)
		--: returns(OfGit)
		return made({ "-c", words.checked_text(value) }, {  })
	end
	function command.config_env(value)
		--: is(value, String)
		--: returns(OfGit)
		return made({ "--config-env=" .. words.checked_text(value) }, {  })
	end
	function command.exec_path(value)
		--: is(value, Optional(Place))
		--: returns(OfGit)
		if value then return made({ "--exec-path=" .. value.path }, { value }) end return made({ "--exec-path" }, {})
	end
	function command.html_path()
		--: returns(OfGit)
		return made({ "--html-path" }, {})
	end
	function command.man_path()
		--: returns(OfGit)
		return made({ "--man-path" }, {})
	end
	function command.info_path()
		--: returns(OfGit)
		return made({ "--info-path" }, {})
	end
	function command.paginate()
		--: returns(OfGit)
		return made({ "--paginate" }, {})
	end
	function command.no_pager()
		--: returns(OfGit)
		return made({ "--no-pager" }, {})
	end
	function command.git_dir(value)
		--: is(value, Place)
		--: returns(OfGit)
		return made({ "--git-dir=" .. value.path }, { value })
	end
	function command.work_tree(value)
		--: is(value, Place)
		--: returns(OfGit)
		return made({ "--work-tree=" .. value.path }, { value })
	end
	function command.namespace(value)
		--: is(value, Place)
		--: returns(OfGit)
		return made({ "--namespace=" .. value.path }, { value })
	end
	function command.bare()
		--: returns(OfGit)
		return made({ "--bare" }, {})
	end
	function command.no_replace_objects()
		--: returns(OfGit)
		return made({ "--no-replace-objects" }, {})
	end
	function command.no_lazy_fetch()
		--: returns(OfGit)
		return made({ "--no-lazy-fetch" }, {})
	end
	function command.no_optional_locks()
		--: returns(OfGit)
		return made({ "--no-optional-locks" }, {})
	end
	function command.no_advice()
		--: returns(OfGit)
		return made({ "--no-advice" }, {})
	end
	function command.literal_pathspecs()
		--: returns(OfGit)
		return made({ "--literal-pathspecs" }, {})
	end
	function command.glob_pathspecs()
		--: returns(OfGit)
		return made({ "--glob-pathspecs" }, {})
	end
	function command.noglob_pathspecs()
		--: returns(OfGit)
		return made({ "--noglob-pathspecs" }, {})
	end
	function command.icase_pathspecs()
		--: returns(OfGit)
		return made({ "--icase-pathspecs" }, {})
	end
	function command.list_cmds(value)
		--: is(value, String)
		--: returns(OfGit)
		return made({ "--list-cmds=" .. words.checked_text(value) }, {  })
	end
	function command.attr_source(value)
		--: is(value, String)
		--: returns(OfGit)
		return made({ "--attr-source=" .. words.checked_text(value) }, {  })
	end
	M.itself = command
end

--: OfGitAdd = { is = "git add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitAdd)
		return { is = "git add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.verbose()
		--: returns(OfGitAdd)
		return made({ "--verbose" }, {})
	end
	function command.dry_run()
		--: returns(OfGitAdd)
		return made({ "--dry-run" }, {})
	end
	function command.force()
		--: returns(OfGitAdd)
		return made({ "--force" }, {})
	end
	function command.interactive()
		--: returns(OfGitAdd)
		return made({ "--interactive" }, {})
	end
	function command.patch()
		--: returns(OfGitAdd)
		return made({ "--patch" }, {})
	end
	function command.dry_run_()
		--: returns(OfGitAdd)
		return made({ "--dry-run" }, {})
	end
	function command.verbose_()
		--: returns(OfGitAdd)
		return made({ "--verbose" }, {})
	end
	function command.force_()
		--: returns(OfGitAdd)
		return made({ "--force" }, {})
	end
	function command.sparse()
		--: returns(OfGitAdd)
		return made({ "--sparse" }, {})
	end
	function command.interactive_()
		--: returns(OfGitAdd)
		return made({ "--interactive" }, {})
	end
	function command.patch_()
		--: returns(OfGitAdd)
		return made({ "--patch" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfGitAdd)
		return made({ "--unified=" .. words.text_from_number(value) }, {  })
	end
	function command.inter_hunk_context(value)
		--: is(value, Number)
		--: returns(OfGitAdd)
		return made({ "--inter-hunk-context=" .. words.text_from_number(value) }, {  })
	end
	function command.edit()
		--: returns(OfGitAdd)
		return made({ "--edit" }, {})
	end
	function command.update()
		--: returns(OfGitAdd)
		return made({ "--update" }, {})
	end
	function command.all()
		--: returns(OfGitAdd)
		return made({ "--all" }, {})
	end
	function command.no_ignore_removal()
		--: returns(OfGitAdd)
		return made({ "--no-ignore-removal" }, {})
	end
	function command.no_all()
		--: returns(OfGitAdd)
		return made({ "--no-all" }, {})
	end
	function command.ignore_removal()
		--: returns(OfGitAdd)
		return made({ "--ignore-removal" }, {})
	end
	function command.intent_to_add()
		--: returns(OfGitAdd)
		return made({ "--intent-to-add" }, {})
	end
	function command.refresh()
		--: returns(OfGitAdd)
		return made({ "--refresh" }, {})
	end
	function command.ignore_errors()
		--: returns(OfGitAdd)
		return made({ "--ignore-errors" }, {})
	end
	function command.ignore_missing()
		--: returns(OfGitAdd)
		return made({ "--ignore-missing" }, {})
	end
	function command.no_warn_embedded_repo()
		--: returns(OfGitAdd)
		return made({ "--no-warn-embedded-repo" }, {})
	end
	function command.renormalize()
		--: returns(OfGitAdd)
		return made({ "--renormalize" }, {})
	end
	function command.resolved()
		--: returns(OfGitAdd)
		return made({ "--resolved" }, {})
	end
	function command.chmod(value)
		--: is(value, String)
		--: returns(OfGitAdd)
		return made({ "--chmod=" .. words.checked_text(value) }, {  })
	end
	function command.pathspec_from_file(value)
		--: is(value, Place)
		--: returns(OfGitAdd)
		return made({ "--pathspec-from-file=" .. value.path }, { value })
	end
	function command.pathspec_file_nul()
		--: returns(OfGitAdd)
		return made({ "--pathspec-file-nul" }, {})
	end
	M.add = command
end

--: OfGitAm = { is = "git am", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitAm, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitAm)
		return { is = "git am", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitAm))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "am" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitAm)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitAm)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitAm)
		return made({ words.checked_text(value) }, {})
	end
	function command.signoff()
		--: returns(OfGitAm)
		return made({ "--signoff" }, {})
	end
	function command.keep()
		--: returns(OfGitAm)
		return made({ "--keep" }, {})
	end
	function command.signoff_()
		--: returns(OfGitAm)
		return made({ "--signoff" }, {})
	end
	function command.keep_()
		--: returns(OfGitAm)
		return made({ "--keep" }, {})
	end
	function command.keep_non_patch()
		--: returns(OfGitAm)
		return made({ "--keep-non-patch" }, {})
	end
	function command.keep_cr()
		--: returns(OfGitAm)
		return made({ "--keep-cr" }, {})
	end
	function command.no_keep_cr()
		--: returns(OfGitAm)
		return made({ "--no-keep-cr" }, {})
	end
	function command.scissors()
		--: returns(OfGitAm)
		return made({ "--scissors" }, {})
	end
	function command.no_scissors()
		--: returns(OfGitAm)
		return made({ "--no-scissors" }, {})
	end
	function command.quoted_cr(value)
		--: is(value, String)
		--: returns(OfGitAm)
		return made({ "--quoted-cr=" .. words.checked_text(value) }, {  })
	end
	function command.empty(value)
		--: is(value, OneOf("drop", "keep", "stop"))
		--: returns(OfGitAm)
		return made({ "--empty=" .. value }, {  })
	end
	function command.message_id()
		--: returns(OfGitAm)
		return made({ "--message-id" }, {})
	end
	function command.no_message_id()
		--: returns(OfGitAm)
		return made({ "--no-message-id" }, {})
	end
	function command.quiet()
		--: returns(OfGitAm)
		return made({ "--quiet" }, {})
	end
	function command.utf8()
		--: returns(OfGitAm)
		return made({ "--utf8" }, {})
	end
	function command.no_utf8()
		--: returns(OfGitAm)
		return made({ "--no-utf8" }, {})
	end
	function command._3way()
		--: returns(OfGitAm)
		return made({ "--3way" }, {})
	end
	function command.no_3way()
		--: returns(OfGitAm)
		return made({ "--no-3way" }, {})
	end
	function command.rerere_autoupdate()
		--: returns(OfGitAm)
		return made({ "--rerere-autoupdate" }, {})
	end
	function command.no_rerere_autoupdate()
		--: returns(OfGitAm)
		return made({ "--no-rerere-autoupdate" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfGitAm)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_whitespace()
		--: returns(OfGitAm)
		return made({ "--ignore-whitespace" }, {})
	end
	function command.whitespace(value)
		--: is(value, String)
		--: returns(OfGitAm)
		return made({ "--whitespace=" .. words.checked_text(value) }, {  })
	end
	function command.directory(value)
		--: is(value, Place)
		--: returns(OfGitAm)
		return made({ "--directory=" .. value.path }, { value })
	end
	function command.exclude(value)
		--: is(value, Place)
		--: returns(OfGitAm)
		return made({ "--exclude=" .. value.path }, { value })
	end
	function command.include(value)
		--: is(value, Place)
		--: returns(OfGitAm)
		return made({ "--include=" .. value.path }, { value })
	end
	function command.reject()
		--: returns(OfGitAm)
		return made({ "--reject" }, {})
	end
	function command.patch_format()
		--: returns(OfGitAm)
		return made({ "--patch-format" }, {})
	end
	function command.interactive()
		--: returns(OfGitAm)
		return made({ "--interactive" }, {})
	end
	function command.verify()
		--: returns(OfGitAm)
		return made({ "--verify" }, {})
	end
	function command.no_verify()
		--: returns(OfGitAm)
		return made({ "--no-verify" }, {})
	end
	function command.committer_date_is_author_date()
		--: returns(OfGitAm)
		return made({ "--committer-date-is-author-date" }, {})
	end
	function command.ignore_date()
		--: returns(OfGitAm)
		return made({ "--ignore-date" }, {})
	end
	function command.skip()
		--: returns(OfGitAm)
		return made({ "--skip" }, {})
	end
	function command.gpg_sign(value)
		--: is(value, Optional(String))
		--: returns(OfGitAm)
		if value then return made({ "--gpg-sign=" .. words.checked_text(value) }, {  }) end return made({ "--gpg-sign" }, {})
	end
	function command.no_gpg_sign()
		--: returns(OfGitAm)
		return made({ "--no-gpg-sign" }, {})
	end
	function command.continue()
		--: returns(OfGitAm)
		return made({ "--continue" }, {})
	end
	function command.resolved()
		--: returns(OfGitAm)
		return made({ "--resolved" }, {})
	end
	function command.resolvemsg(value)
		--: is(value, String)
		--: returns(OfGitAm)
		return made({ "--resolvemsg=" .. words.checked_text(value) }, {  })
	end
	function command.abort()
		--: returns(OfGitAm)
		return made({ "--abort" }, {})
	end
	function command.quit()
		--: returns(OfGitAm)
		return made({ "--quit" }, {})
	end
	function command.retry()
		--: returns(OfGitAm)
		return made({ "--retry" }, {})
	end
	function command.show_current_patch(value)
		--: is(value, Optional(OneOf("diff", "raw")))
		--: returns(OfGitAm)
		if value then return made({ "--show-current-patch=" .. value }, {  }) end return made({ "--show-current-patch" }, {})
	end
	function command.allow_empty()
		--: returns(OfGitAm)
		return made({ "--allow-empty" }, {})
	end
	M.am = command
end

--: OfGitAnnotate = { is = "git annotate", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitAnnotate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitAnnotate)
		return { is = "git annotate", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitAnnotate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "annotate" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitAnnotate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitAnnotate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitAnnotate)
		return made({ words.checked_text(value) }, {})
	end
	function command.b()
		--: returns(OfGitAnnotate)
		return made({ "-b" }, {})
	end
	function command.root()
		--: returns(OfGitAnnotate)
		return made({ "--root" }, {})
	end
	function command.show_stats()
		--: returns(OfGitAnnotate)
		return made({ "--show-stats" }, {})
	end
	function command.L(value)
		--: is(value, String)
		--: returns(OfGitAnnotate)
		return made({ "-L", words.checked_text(value) }, {  })
	end
	function command.L_(value)
		--: is(value, String)
		--: returns(OfGitAnnotate)
		return made({ "-L", words.checked_text(value) }, {  })
	end
	function command.l()
		--: returns(OfGitAnnotate)
		return made({ "-l" }, {})
	end
	function command.t()
		--: returns(OfGitAnnotate)
		return made({ "-t" }, {})
	end
	function command.S(value)
		--: is(value, Place)
		--: returns(OfGitAnnotate)
		return made({ "-S", value.path }, { value })
	end
	function command.reverse(value)
		--: is(value, String)
		--: returns(OfGitAnnotate)
		return made({ "--reverse", words.checked_text(value) }, {  })
	end
	function command.first_parent()
		--: returns(OfGitAnnotate)
		return made({ "--first-parent" }, {})
	end
	function command.porcelain()
		--: returns(OfGitAnnotate)
		return made({ "--porcelain" }, {})
	end
	function command.line_porcelain()
		--: returns(OfGitAnnotate)
		return made({ "--line-porcelain" }, {})
	end
	function command.incremental()
		--: returns(OfGitAnnotate)
		return made({ "--incremental" }, {})
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfGitAnnotate)
		return made({ "--encoding=" .. words.checked_text(value) }, {  })
	end
	function command.contents(value)
		--: is(value, Place)
		--: returns(OfGitAnnotate)
		return made({ "--contents", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfGitAnnotate)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.progress()
		--: returns(OfGitAnnotate)
		return made({ "--progress" }, {})
	end
	function command.no_progress()
		--: returns(OfGitAnnotate)
		return made({ "--no-progress" }, {})
	end
	function command.M(value)
		--: is(value, Optional(Number))
		--: returns(OfGitAnnotate)
		if value then return made({ "-M" .. words.text_from_number(value) }, {  }) end return made({ "-M" }, {})
	end
	function command.C(value)
		--: is(value, Optional(Number))
		--: returns(OfGitAnnotate)
		if value then return made({ "-C" .. words.text_from_number(value) }, {  }) end return made({ "-C" }, {})
	end
	function command.ignore_rev(value)
		--: is(value, String)
		--: returns(OfGitAnnotate)
		return made({ "--ignore-rev", words.checked_text(value) }, {  })
	end
	function command.ignore_revs_file(value)
		--: is(value, Place)
		--: returns(OfGitAnnotate)
		return made({ "--ignore-revs-file", value.path }, { value })
	end
	function command.color_lines()
		--: returns(OfGitAnnotate)
		return made({ "--color-lines" }, {})
	end
	function command.color_by_age()
		--: returns(OfGitAnnotate)
		return made({ "--color-by-age" }, {})
	end
	function command.h()
		--: returns(OfGitAnnotate)
		return made({ "-h" }, {})
	end
	M.annotate = command
end

--: OfGitApply = { is = "git apply", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitApply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitApply)
		return { is = "git apply", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitApply))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "apply" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitApply)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitApply)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitApply)
		return made({ words.checked_text(value) }, {})
	end
	function command.stat()
		--: returns(OfGitApply)
		return made({ "--stat" }, {})
	end
	function command.numstat()
		--: returns(OfGitApply)
		return made({ "--numstat" }, {})
	end
	function command.summary()
		--: returns(OfGitApply)
		return made({ "--summary" }, {})
	end
	function command.check()
		--: returns(OfGitApply)
		return made({ "--check" }, {})
	end
	function command.index()
		--: returns(OfGitApply)
		return made({ "--index" }, {})
	end
	function command.cached()
		--: returns(OfGitApply)
		return made({ "--cached" }, {})
	end
	function command.intent_to_add()
		--: returns(OfGitApply)
		return made({ "--intent-to-add" }, {})
	end
	function command._3way()
		--: returns(OfGitApply)
		return made({ "--3way" }, {})
	end
	function command.ours()
		--: returns(OfGitApply)
		return made({ "--ours" }, {})
	end
	function command.theirs()
		--: returns(OfGitApply)
		return made({ "--theirs" }, {})
	end
	function command.union()
		--: returns(OfGitApply)
		return made({ "--union" }, {})
	end
	function command.build_fake_ancestor(value)
		--: is(value, Place)
		--: returns(OfGitApply)
		return made({ "--build-fake-ancestor=" .. value.path }, { value })
	end
	function command.reverse()
		--: returns(OfGitApply)
		return made({ "--reverse" }, {})
	end
	function command.reject()
		--: returns(OfGitApply)
		return made({ "--reject" }, {})
	end
	function command.z()
		--: returns(OfGitApply)
		return made({ "-z" }, {})
	end
	function command.p(value)
		--: is(value, Number)
		--: returns(OfGitApply)
		return made({ "-p" .. words.text_from_number(value) }, {  })
	end
	function command.C(value)
		--: is(value, Number)
		--: returns(OfGitApply)
		return made({ "-C" .. words.text_from_number(value) }, {  })
	end
	function command.unidiff_zero()
		--: returns(OfGitApply)
		return made({ "--unidiff-zero" }, {})
	end
	function command.apply()
		--: returns(OfGitApply)
		return made({ "--apply" }, {})
	end
	function command.no_add()
		--: returns(OfGitApply)
		return made({ "--no-add" }, {})
	end
	function command.allow_binary_replacement()
		--: returns(OfGitApply)
		return made({ "--allow-binary-replacement" }, {})
	end
	function command.binary()
		--: returns(OfGitApply)
		return made({ "--binary" }, {})
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfGitApply)
		return made({ "--exclude=" .. words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfGitApply)
		return made({ "--include=" .. words.checked_text(value) }, {  })
	end
	function command.ignore_space_change()
		--: returns(OfGitApply)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_whitespace()
		--: returns(OfGitApply)
		return made({ "--ignore-whitespace" }, {})
	end
	function command.whitespace(value)
		--: is(value, String)
		--: returns(OfGitApply)
		return made({ "--whitespace=" .. words.checked_text(value) }, {  })
	end
	function command.inaccurate_eof()
		--: returns(OfGitApply)
		return made({ "--inaccurate-eof" }, {})
	end
	function command.verbose()
		--: returns(OfGitApply)
		return made({ "--verbose" }, {})
	end
	function command.quiet()
		--: returns(OfGitApply)
		return made({ "--quiet" }, {})
	end
	function command.recount()
		--: returns(OfGitApply)
		return made({ "--recount" }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfGitApply)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.unsafe_paths()
		--: returns(OfGitApply)
		return made({ "--unsafe-paths" }, {})
	end
	function command.allow_empty()
		--: returns(OfGitApply)
		return made({ "--allow-empty" }, {})
	end
	M.apply = command
end

--: OfGitArchimport = { is = "git archimport", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitArchimport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitArchimport)
		return { is = "git archimport", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitArchimport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "archimport" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitArchimport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitArchimport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitArchimport)
		return made({ words.checked_text(value) }, {})
	end
	function command.h()
		--: returns(OfGitArchimport)
		return made({ "-h" }, {})
	end
	function command.v()
		--: returns(OfGitArchimport)
		return made({ "-v" }, {})
	end
	function command.T()
		--: returns(OfGitArchimport)
		return made({ "-T" }, {})
	end
	function command.f()
		--: returns(OfGitArchimport)
		return made({ "-f" }, {})
	end
	function command.o()
		--: returns(OfGitArchimport)
		return made({ "-o" }, {})
	end
	function command.D(value)
		--: is(value, String)
		--: returns(OfGitArchimport)
		return made({ "-D", words.checked_text(value) }, {  })
	end
	function command.a()
		--: returns(OfGitArchimport)
		return made({ "-a" }, {})
	end
	function command.t(value)
		--: is(value, String)
		--: returns(OfGitArchimport)
		return made({ "-t", words.checked_text(value) }, {  })
	end
	M.archimport = command
end

--: OfGitArchive = { is = "git archive", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitArchive, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitArchive)
		return { is = "git archive", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitArchive))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "archive" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitArchive)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitArchive)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitArchive)
		return made({ words.checked_text(value) }, {})
	end
	function command.list()
		--: returns(OfGitArchive)
		return made({ "--list" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfGitArchive)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command.list_()
		--: returns(OfGitArchive)
		return made({ "--list" }, {})
	end
	function command.verbose()
		--: returns(OfGitArchive)
		return made({ "--verbose" }, {})
	end
	function command.prefix(value)
		--: is(value, String)
		--: returns(OfGitArchive)
		return made({ "--prefix=" .. words.checked_text(value) }, {  })
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfGitArchive)
		return made({ "--output=" .. value.path }, { value })
	end
	function command.add_file(value)
		--: is(value, Place)
		--: returns(OfGitArchive)
		return made({ "--add-file=" .. value.path }, { value })
	end
	function command.add_virtual_file(value)
		--: is(value, String)
		--: returns(OfGitArchive)
		return made({ "--add-virtual-file=" .. words.checked_text(value) }, {  })
	end
	function command.worktree_attributes()
		--: returns(OfGitArchive)
		return made({ "--worktree-attributes" }, {})
	end
	function command.mtime(value)
		--: is(value, String)
		--: returns(OfGitArchive)
		return made({ "--mtime=" .. words.checked_text(value) }, {  })
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfGitArchive)
		return made({ "--remote=" .. words.checked_text(value) }, {  })
	end
	function command.exec(value)
		--: is(value, String)
		--: returns(OfGitArchive)
		return made({ "--exec=" .. words.checked_text(value) }, {  })
	end
	M.archive = command
end

--: OfGitBackfill = { is = "git backfill", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitBackfill, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitBackfill)
		return { is = "git backfill", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitBackfill))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "backfill" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitBackfill)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitBackfill)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitBackfill)
		return made({ words.checked_text(value) }, {})
	end
	function command.min_batch_size(value)
		--: is(value, Number)
		--: returns(OfGitBackfill)
		return made({ "--min-batch-size=" .. words.text_from_number(value) }, {  })
	end
	function command.sparse()
		--: returns(OfGitBackfill)
		return made({ "--sparse" }, {})
	end
	function command.no_sparse()
		--: returns(OfGitBackfill)
		return made({ "--no-sparse" }, {})
	end
	function command.include_edges()
		--: returns(OfGitBackfill)
		return made({ "--include-edges" }, {})
	end
	function command.no_include_edges()
		--: returns(OfGitBackfill)
		return made({ "--no-include-edges" }, {})
	end
	M.backfill = command
end

--: OfGitBisect = { is = "git bisect", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitBisect)
		return { is = "git bisect", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitBisect))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "bisect" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitBisect)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitBisect)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitBisect)
		return made({ words.checked_text(value) }, {})
	end
	function command.term_(value)
		--: is(value, OneOf("bad", "new"))
		--: returns(OfGitBisect)
		return made({ "--term-" .. value }, {  })
	end
	function command.no_checkout()
		--: returns(OfGitBisect)
		return made({ "--no-checkout" }, {})
	end
	function command.first_parent()
		--: returns(OfGitBisect)
		return made({ "--first-parent" }, {})
	end
	function command.reset_when_found(value)
		--: is(value, Optional(String))
		--: returns(OfGitBisect)
		if value then return made({ "--reset-when-found=" .. words.checked_text(value) }, {  }) end return made({ "--reset-when-found" }, {})
	end
	M.bisect = command
end

--: OfGitBlame = { is = "git blame", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitBlame, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitBlame)
		return { is = "git blame", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitBlame))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "blame" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitBlame)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitBlame)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitBlame)
		return made({ words.checked_text(value) }, {})
	end
	function command.b()
		--: returns(OfGitBlame)
		return made({ "-b" }, {})
	end
	function command.root()
		--: returns(OfGitBlame)
		return made({ "--root" }, {})
	end
	function command.show_stats()
		--: returns(OfGitBlame)
		return made({ "--show-stats" }, {})
	end
	function command.L(value)
		--: is(value, String)
		--: returns(OfGitBlame)
		return made({ "-L", words.checked_text(value) }, {  })
	end
	function command.L_(value)
		--: is(value, String)
		--: returns(OfGitBlame)
		return made({ "-L", words.checked_text(value) }, {  })
	end
	function command.l()
		--: returns(OfGitBlame)
		return made({ "-l" }, {})
	end
	function command.t()
		--: returns(OfGitBlame)
		return made({ "-t" }, {})
	end
	function command.S(value)
		--: is(value, Place)
		--: returns(OfGitBlame)
		return made({ "-S", value.path }, { value })
	end
	function command.reverse(value)
		--: is(value, String)
		--: returns(OfGitBlame)
		return made({ "--reverse", words.checked_text(value) }, {  })
	end
	function command.first_parent()
		--: returns(OfGitBlame)
		return made({ "--first-parent" }, {})
	end
	function command.porcelain()
		--: returns(OfGitBlame)
		return made({ "--porcelain" }, {})
	end
	function command.line_porcelain()
		--: returns(OfGitBlame)
		return made({ "--line-porcelain" }, {})
	end
	function command.incremental()
		--: returns(OfGitBlame)
		return made({ "--incremental" }, {})
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfGitBlame)
		return made({ "--encoding=" .. words.checked_text(value) }, {  })
	end
	function command.contents(value)
		--: is(value, Place)
		--: returns(OfGitBlame)
		return made({ "--contents", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfGitBlame)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.progress()
		--: returns(OfGitBlame)
		return made({ "--progress" }, {})
	end
	function command.no_progress()
		--: returns(OfGitBlame)
		return made({ "--no-progress" }, {})
	end
	function command.M(value)
		--: is(value, Optional(Number))
		--: returns(OfGitBlame)
		if value then return made({ "-M" .. words.text_from_number(value) }, {  }) end return made({ "-M" }, {})
	end
	function command.C(value)
		--: is(value, Optional(Number))
		--: returns(OfGitBlame)
		if value then return made({ "-C" .. words.text_from_number(value) }, {  }) end return made({ "-C" }, {})
	end
	function command.ignore_rev(value)
		--: is(value, String)
		--: returns(OfGitBlame)
		return made({ "--ignore-rev", words.checked_text(value) }, {  })
	end
	function command.ignore_revs_file(value)
		--: is(value, Place)
		--: returns(OfGitBlame)
		return made({ "--ignore-revs-file", value.path }, { value })
	end
	function command.color_lines()
		--: returns(OfGitBlame)
		return made({ "--color-lines" }, {})
	end
	function command.color_by_age()
		--: returns(OfGitBlame)
		return made({ "--color-by-age" }, {})
	end
	function command.h()
		--: returns(OfGitBlame)
		return made({ "-h" }, {})
	end
	function command.c()
		--: returns(OfGitBlame)
		return made({ "-c" }, {})
	end
	function command.score_debug()
		--: returns(OfGitBlame)
		return made({ "--score-debug" }, {})
	end
	function command.show_name()
		--: returns(OfGitBlame)
		return made({ "--show-name" }, {})
	end
	function command.show_number()
		--: returns(OfGitBlame)
		return made({ "--show-number" }, {})
	end
	function command.s()
		--: returns(OfGitBlame)
		return made({ "-s" }, {})
	end
	function command.show_email()
		--: returns(OfGitBlame)
		return made({ "--show-email" }, {})
	end
	function command.w()
		--: returns(OfGitBlame)
		return made({ "-w" }, {})
	end
	function command.diff_algorithm(value)
		--: is(value, OneOf("patience", "minimal", "histogram", "myers"))
		--: returns(OfGitBlame)
		return made({ "--diff-algorithm=" .. value }, {  })
	end
	function command.abbrev(value)
		--: is(value, Number)
		--: returns(OfGitBlame)
		return made({ "--abbrev=" .. words.text_from_number(value) }, {  })
	end
	M.blame = command
end

--: OfGitBranch = { is = "git branch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitBranch)
		return { is = "git branch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitBranch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "branch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitBranch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitBranch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitBranch)
		return made({ words.checked_text(value) }, {})
	end
	function command.track(value)
		--: is(value, Optional(OneOf("direct", "inherit")))
		--: returns(OfGitBranch)
		if value then return made({ "--track=" .. value }, {  }) end return made({ "--track" }, {})
	end
	function command.set_upstream_to(value)
		--: is(value, String)
		--: returns(OfGitBranch)
		return made({ "--set-upstream-to=" .. words.checked_text(value) }, {  })
	end
	function command.delete()
		--: returns(OfGitBranch)
		return made({ "--delete" }, {})
	end
	function command.D()
		--: returns(OfGitBranch)
		return made({ "-D" }, {})
	end
	function command.create_reflog()
		--: returns(OfGitBranch)
		return made({ "--create-reflog" }, {})
	end
	function command.force()
		--: returns(OfGitBranch)
		return made({ "--force" }, {})
	end
	function command.move()
		--: returns(OfGitBranch)
		return made({ "--move" }, {})
	end
	function command.M()
		--: returns(OfGitBranch)
		return made({ "-M" }, {})
	end
	function command.copy()
		--: returns(OfGitBranch)
		return made({ "--copy" }, {})
	end
	function command.C()
		--: returns(OfGitBranch)
		return made({ "-C" }, {})
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfGitBranch)
		if value then return made({ "--color=" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.no_color()
		--: returns(OfGitBranch)
		return made({ "--no-color" }, {})
	end
	function command.ignore_case()
		--: returns(OfGitBranch)
		return made({ "--ignore-case" }, {})
	end
	function command.omit_empty()
		--: returns(OfGitBranch)
		return made({ "--omit-empty" }, {})
	end
	function command.column(value)
		--: is(value, Optional(String))
		--: returns(OfGitBranch)
		if value then return made({ "--column=" .. words.checked_text(value) }, {  }) end return made({ "--column" }, {})
	end
	function command.no_column()
		--: returns(OfGitBranch)
		return made({ "--no-column" }, {})
	end
	function command.sort(value)
		--: is(value, String)
		--: returns(OfGitBranch)
		return made({ "--sort=" .. words.checked_text(value) }, {  })
	end
	function command.remotes()
		--: returns(OfGitBranch)
		return made({ "--remotes" }, {})
	end
	function command.all()
		--: returns(OfGitBranch)
		return made({ "--all" }, {})
	end
	function command.list()
		--: returns(OfGitBranch)
		return made({ "--list" }, {})
	end
	function command.show_current()
		--: returns(OfGitBranch)
		return made({ "--show-current" }, {})
	end
	function command.delete_merged(value)
		--: is(value, String)
		--: returns(OfGitBranch)
		return made({ "--delete-merged", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfGitBranch)
		return made({ "--dry-run" }, {})
	end
	function command.vv()
		--: returns(OfGitBranch)
		return made({ "-vv" }, {})
	end
	function command.verbose()
		--: returns(OfGitBranch)
		return made({ "--verbose" }, {})
	end
	function command.quiet()
		--: returns(OfGitBranch)
		return made({ "--quiet" }, {})
	end
	function command.abbrev(value)
		--: is(value, Number)
		--: returns(OfGitBranch)
		return made({ "--abbrev=" .. words.text_from_number(value) }, {  })
	end
	function command.no_abbrev()
		--: returns(OfGitBranch)
		return made({ "--no-abbrev" }, {})
	end
	function command.track_(value)
		--: is(value, Optional(OneOf("direct", "inherit")))
		--: returns(OfGitBranch)
		if value then return made({ "--track=" .. value }, {  }) end return made({ "--track" }, {})
	end
	function command.no_track()
		--: returns(OfGitBranch)
		return made({ "--no-track" }, {})
	end
	function command.recurse_submodules()
		--: returns(OfGitBranch)
		return made({ "--recurse-submodules" }, {})
	end
	function command.set_upstream()
		--: returns(OfGitBranch)
		return made({ "--set-upstream" }, {})
	end
	function command.set_upstream_to_(value)
		--: is(value, String)
		--: returns(OfGitBranch)
		return made({ "--set-upstream-to=" .. words.checked_text(value) }, {  })
	end
	function command.unset_upstream()
		--: returns(OfGitBranch)
		return made({ "--unset-upstream" }, {})
	end
	function command.edit_description()
		--: returns(OfGitBranch)
		return made({ "--edit-description" }, {})
	end
	function command.contains(value)
		--: is(value, Optional(String))
		--: returns(OfGitBranch)
		if value then return made({ "--contains", words.checked_text(value) }, {  }) end return made({ "--contains" }, {})
	end
	function command.no_contains(value)
		--: is(value, Optional(String))
		--: returns(OfGitBranch)
		if value then return made({ "--no-contains", words.checked_text(value) }, {  }) end return made({ "--no-contains" }, {})
	end
	function command.merged(value)
		--: is(value, Optional(String))
		--: returns(OfGitBranch)
		if value then return made({ "--merged", words.checked_text(value) }, {  }) end return made({ "--merged" }, {})
	end
	function command.no_merged(value)
		--: is(value, Optional(String))
		--: returns(OfGitBranch)
		if value then return made({ "--no-merged", words.checked_text(value) }, {  }) end return made({ "--no-merged" }, {})
	end
	function command.forked(value)
		--: is(value, String)
		--: returns(OfGitBranch)
		return made({ "--forked", words.checked_text(value) }, {  })
	end
	function command.points_at(value)
		--: is(value, String)
		--: returns(OfGitBranch)
		return made({ "--points-at", words.checked_text(value) }, {  })
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfGitBranch)
		return made({ "--format", words.checked_text(value) }, {  })
	end
	M.branch = command
end

--: OfGitBugreport = { is = "git bugreport", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitBugreport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitBugreport)
		return { is = "git bugreport", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitBugreport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "bugreport" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitBugreport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitBugreport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitBugreport)
		return made({ words.checked_text(value) }, {})
	end
	function command.output_directory()
		--: returns(OfGitBugreport)
		return made({ "--output-directory" }, {})
	end
	function command.output_directory_(value)
		--: is(value, Place)
		--: returns(OfGitBugreport)
		return made({ "--output-directory", value.path }, { value })
	end
	function command.suffix(value)
		--: is(value, String)
		--: returns(OfGitBugreport)
		return made({ "--suffix", words.checked_text(value) }, {  })
	end
	function command.no_suffix()
		--: returns(OfGitBugreport)
		return made({ "--no-suffix" }, {})
	end
	function command.no_diagnose()
		--: returns(OfGitBugreport)
		return made({ "--no-diagnose" }, {})
	end
	function command.diagnose(value)
		--: is(value, Optional(String))
		--: returns(OfGitBugreport)
		if value then return made({ "--diagnose=" .. words.checked_text(value) }, {  }) end return made({ "--diagnose" }, {})
	end
	M.bugreport = command
end

--: OfGitBundle = { is = "git bundle", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitBundle, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitBundle)
		return { is = "git bundle", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitBundle))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "bundle" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitBundle)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitBundle)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitBundle)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfGitBundle)
		return made({ "--quiet" }, {})
	end
	function command.progress()
		--: returns(OfGitBundle)
		return made({ "--progress" }, {})
	end
	function command.version(value)
		--: is(value, String)
		--: returns(OfGitBundle)
		return made({ "--version=" .. words.checked_text(value) }, {  })
	end
	function command.quiet_()
		--: returns(OfGitBundle)
		return made({ "--quiet" }, {})
	end
	M.bundle = command
end

--: OfGitCatFile = { is = "git cat-file", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCatFile, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCatFile)
		return { is = "git cat-file", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCatFile))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "cat-file" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCatFile)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCatFile)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCatFile)
		return made({ words.checked_text(value) }, {})
	end
	function command.t()
		--: returns(OfGitCatFile)
		return made({ "-t" }, {})
	end
	function command.s()
		--: returns(OfGitCatFile)
		return made({ "-s" }, {})
	end
	function command.e()
		--: returns(OfGitCatFile)
		return made({ "-e" }, {})
	end
	function command.p()
		--: returns(OfGitCatFile)
		return made({ "-p" }, {})
	end
	function command.mailmap()
		--: returns(OfGitCatFile)
		return made({ "--mailmap" }, {})
	end
	function command.no_mailmap()
		--: returns(OfGitCatFile)
		return made({ "--no-mailmap" }, {})
	end
	function command.use_mailmap()
		--: returns(OfGitCatFile)
		return made({ "--use-mailmap" }, {})
	end
	function command.no_use_mailmap()
		--: returns(OfGitCatFile)
		return made({ "--no-use-mailmap" }, {})
	end
	function command.textconv()
		--: returns(OfGitCatFile)
		return made({ "--textconv" }, {})
	end
	function command.filters()
		--: returns(OfGitCatFile)
		return made({ "--filters" }, {})
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfGitCatFile)
		return made({ "--filter=" .. words.checked_text(value) }, {  })
	end
	function command.no_filter()
		--: returns(OfGitCatFile)
		return made({ "--no-filter" }, {})
	end
	function command.path_(value)
		--: is(value, Place)
		--: returns(OfGitCatFile)
		return made({ "--path=" .. value.path }, { value })
	end
	function command.batch()
		--: returns(OfGitCatFile)
		return made({ "--batch" }, {})
	end
	function command.batch_(value)
		--: is(value, String)
		--: returns(OfGitCatFile)
		return made({ "--batch=" .. words.checked_text(value) }, {  })
	end
	function command.batch_check()
		--: returns(OfGitCatFile)
		return made({ "--batch-check" }, {})
	end
	function command.batch_check_(value)
		--: is(value, String)
		--: returns(OfGitCatFile)
		return made({ "--batch-check=" .. words.checked_text(value) }, {  })
	end
	function command.batch_command()
		--: returns(OfGitCatFile)
		return made({ "--batch-command" }, {})
	end
	function command.batch_command_(value)
		--: is(value, String)
		--: returns(OfGitCatFile)
		return made({ "--batch-command=" .. words.checked_text(value) }, {  })
	end
	function command.batch_all_objects()
		--: returns(OfGitCatFile)
		return made({ "--batch-all-objects" }, {})
	end
	function command.buffer()
		--: returns(OfGitCatFile)
		return made({ "--buffer" }, {})
	end
	function command.unordered()
		--: returns(OfGitCatFile)
		return made({ "--unordered" }, {})
	end
	function command.follow_symlinks()
		--: returns(OfGitCatFile)
		return made({ "--follow-symlinks" }, {})
	end
	function command.Z()
		--: returns(OfGitCatFile)
		return made({ "-Z" }, {})
	end
	function command.z()
		--: returns(OfGitCatFile)
		return made({ "-z" }, {})
	end
	M.cat_file = command
end

--: OfGitCheckAttr = { is = "git check-attr", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCheckAttr, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCheckAttr)
		return { is = "git check-attr", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCheckAttr))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "check-attr" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCheckAttr)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCheckAttr)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCheckAttr)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfGitCheckAttr)
		return made({ "--all" }, {})
	end
	function command.all_()
		--: returns(OfGitCheckAttr)
		return made({ "--all" }, {})
	end
	function command.cached()
		--: returns(OfGitCheckAttr)
		return made({ "--cached" }, {})
	end
	function command.stdin()
		--: returns(OfGitCheckAttr)
		return made({ "--stdin" }, {})
	end
	function command.z()
		--: returns(OfGitCheckAttr)
		return made({ "-z" }, {})
	end
	function command.source(value)
		--: is(value, String)
		--: returns(OfGitCheckAttr)
		return made({ "--source=" .. words.checked_text(value) }, {  })
	end
	M.check_attr = command
end

--: OfGitCheckIgnore = { is = "git check-ignore", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCheckIgnore, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCheckIgnore)
		return { is = "git check-ignore", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCheckIgnore))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "check-ignore" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCheckIgnore)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCheckIgnore)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCheckIgnore)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfGitCheckIgnore)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfGitCheckIgnore)
		return made({ "--verbose" }, {})
	end
	function command.stdin()
		--: returns(OfGitCheckIgnore)
		return made({ "--stdin" }, {})
	end
	function command.z()
		--: returns(OfGitCheckIgnore)
		return made({ "-z" }, {})
	end
	function command.non_matching()
		--: returns(OfGitCheckIgnore)
		return made({ "--non-matching" }, {})
	end
	function command.no_index()
		--: returns(OfGitCheckIgnore)
		return made({ "--no-index" }, {})
	end
	M.check_ignore = command
end

--: OfGitCheckMailmap = { is = "git check-mailmap", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCheckMailmap, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCheckMailmap)
		return { is = "git check-mailmap", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCheckMailmap))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "check-mailmap" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCheckMailmap)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCheckMailmap)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCheckMailmap)
		return made({ words.checked_text(value) }, {})
	end
	function command.stdin()
		--: returns(OfGitCheckMailmap)
		return made({ "--stdin" }, {})
	end
	function command.mailmap_file(value)
		--: is(value, Place)
		--: returns(OfGitCheckMailmap)
		return made({ "--mailmap-file=" .. value.path }, { value })
	end
	function command.mailmap_blob(value)
		--: is(value, String)
		--: returns(OfGitCheckMailmap)
		return made({ "--mailmap-blob=" .. words.checked_text(value) }, {  })
	end
	M.check_mailmap = command
end

--: OfGitCheckRefFormat = { is = "git check-ref-format", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCheckRefFormat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCheckRefFormat)
		return { is = "git check-ref-format", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCheckRefFormat))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "check-ref-format" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCheckRefFormat)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCheckRefFormat)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCheckRefFormat)
		return made({ words.checked_text(value) }, {})
	end
	function command.branch()
		--: returns(OfGitCheckRefFormat)
		return made({ "--branch" }, {})
	end
	function command.allow_onelevel()
		--: returns(OfGitCheckRefFormat)
		return made({ "--allow-onelevel" }, {})
	end
	function command.no_allow_onelevel()
		--: returns(OfGitCheckRefFormat)
		return made({ "--no-allow-onelevel" }, {})
	end
	function command.refspec_pattern()
		--: returns(OfGitCheckRefFormat)
		return made({ "--refspec-pattern" }, {})
	end
	function command.normalize()
		--: returns(OfGitCheckRefFormat)
		return made({ "--normalize" }, {})
	end
	M.check_ref_format = command
end

--: OfGitCheckout = { is = "git checkout", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCheckout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCheckout)
		return { is = "git checkout", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCheckout))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "checkout" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCheckout)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCheckout)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCheckout)
		return made({ words.checked_text(value) }, {})
	end
	function command.detach()
		--: returns(OfGitCheckout)
		return made({ "--detach" }, {})
	end
	function command.theirs()
		--: returns(OfGitCheckout)
		return made({ "--theirs" }, {})
	end
	function command.patch()
		--: returns(OfGitCheckout)
		return made({ "--patch" }, {})
	end
	function command.quiet()
		--: returns(OfGitCheckout)
		return made({ "--quiet" }, {})
	end
	function command.progress()
		--: returns(OfGitCheckout)
		return made({ "--progress" }, {})
	end
	function command.no_progress()
		--: returns(OfGitCheckout)
		return made({ "--no-progress" }, {})
	end
	function command.force()
		--: returns(OfGitCheckout)
		return made({ "--force" }, {})
	end
	function command.ours()
		--: returns(OfGitCheckout)
		return made({ "--ours" }, {})
	end
	function command.theirs_()
		--: returns(OfGitCheckout)
		return made({ "--theirs" }, {})
	end
	function command.b(value)
		--: is(value, String)
		--: returns(OfGitCheckout)
		return made({ "-b", words.checked_text(value) }, {  })
	end
	function command.B(value)
		--: is(value, String)
		--: returns(OfGitCheckout)
		return made({ "-B", words.checked_text(value) }, {  })
	end
	function command.track(value)
		--: is(value, Optional(OneOf("direct", "inherit")))
		--: returns(OfGitCheckout)
		if value then return made({ "--track=" .. value }, {  }) end return made({ "--track" }, {})
	end
	function command.no_track()
		--: returns(OfGitCheckout)
		return made({ "--no-track" }, {})
	end
	function command.guess()
		--: returns(OfGitCheckout)
		return made({ "--guess" }, {})
	end
	function command.no_guess()
		--: returns(OfGitCheckout)
		return made({ "--no-guess" }, {})
	end
	function command.l()
		--: returns(OfGitCheckout)
		return made({ "-l" }, {})
	end
	function command.detach_()
		--: returns(OfGitCheckout)
		return made({ "--detach" }, {})
	end
	function command.orphan(value)
		--: is(value, String)
		--: returns(OfGitCheckout)
		return made({ "--orphan", words.checked_text(value) }, {  })
	end
	function command.ignore_skip_worktree_bits()
		--: returns(OfGitCheckout)
		return made({ "--ignore-skip-worktree-bits" }, {})
	end
	function command.merge()
		--: returns(OfGitCheckout)
		return made({ "--merge" }, {})
	end
	function command.conflict(value)
		--: is(value, String)
		--: returns(OfGitCheckout)
		return made({ "--conflict=" .. words.checked_text(value) }, {  })
	end
	function command.patch_()
		--: returns(OfGitCheckout)
		return made({ "--patch" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfGitCheckout)
		return made({ "--unified=" .. words.text_from_number(value) }, {  })
	end
	function command.inter_hunk_context(value)
		--: is(value, Number)
		--: returns(OfGitCheckout)
		return made({ "--inter-hunk-context=" .. words.text_from_number(value) }, {  })
	end
	function command.ignore_other_worktrees()
		--: returns(OfGitCheckout)
		return made({ "--ignore-other-worktrees" }, {})
	end
	function command.overwrite_ignore()
		--: returns(OfGitCheckout)
		return made({ "--overwrite-ignore" }, {})
	end
	function command.no_overwrite_ignore()
		--: returns(OfGitCheckout)
		return made({ "--no-overwrite-ignore" }, {})
	end
	function command.recurse_submodules()
		--: returns(OfGitCheckout)
		return made({ "--recurse-submodules" }, {})
	end
	function command.no_recurse_submodules()
		--: returns(OfGitCheckout)
		return made({ "--no-recurse-submodules" }, {})
	end
	function command.overlay()
		--: returns(OfGitCheckout)
		return made({ "--overlay" }, {})
	end
	function command.no_overlay()
		--: returns(OfGitCheckout)
		return made({ "--no-overlay" }, {})
	end
	function command.pathspec_from_file(value)
		--: is(value, Place)
		--: returns(OfGitCheckout)
		return made({ "--pathspec-from-file=" .. value.path }, { value })
	end
	function command.pathspec_file_nul()
		--: returns(OfGitCheckout)
		return made({ "--pathspec-file-nul" }, {})
	end
	M.checkout = command
end

--: OfGitCheckoutCheckout = { is = "git checkout checkout", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCheckoutCheckout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCheckoutCheckout)
		return { is = "git checkout checkout", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCheckoutCheckout))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "checkout", "checkout" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCheckoutCheckout)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCheckoutCheckout)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCheckoutCheckout)
		return made({ words.checked_text(value) }, {})
	end
	function command.b(value)
		--: is(value, String)
		--: returns(OfGitCheckoutCheckout)
		return made({ "-b", words.checked_text(value) }, {  })
	end
	function command.B(value)
		--: is(value, String)
		--: returns(OfGitCheckoutCheckout)
		return made({ "-B", words.checked_text(value) }, {  })
	end
	function command.detach()
		--: returns(OfGitCheckoutCheckout)
		return made({ "--detach" }, {})
	end
	function command.pathspec_from_file(value)
		--: is(value, Place)
		--: returns(OfGitCheckoutCheckout)
		return made({ "--pathspec-from-file=" .. value.path }, { value })
	end
	function command.pathspec_file_nul()
		--: returns(OfGitCheckoutCheckout)
		return made({ "--pathspec-file-nul" }, {})
	end
	function command.f()
		--: returns(OfGitCheckoutCheckout)
		return made({ "-f" }, {})
	end
	function command.ours()
		--: returns(OfGitCheckoutCheckout)
		return made({ "--ours" }, {})
	end
	function command.theirs()
		--: returns(OfGitCheckoutCheckout)
		return made({ "--theirs" }, {})
	end
	function command.m()
		--: returns(OfGitCheckoutCheckout)
		return made({ "-m" }, {})
	end
	function command.conflict(value)
		--: is(value, String)
		--: returns(OfGitCheckoutCheckout)
		return made({ "--conflict=" .. words.checked_text(value) }, {  })
	end
	function command.p()
		--: returns(OfGitCheckoutCheckout)
		return made({ "-p" }, {})
	end
	function command.patch()
		--: returns(OfGitCheckoutCheckout)
		return made({ "--patch" }, {})
	end
	M.checkout_checkout = command
end

--: OfGitCheckoutIndex = { is = "git checkout-index", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCheckoutIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCheckoutIndex)
		return { is = "git checkout-index", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCheckoutIndex))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "checkout-index" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCheckoutIndex)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCheckoutIndex)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCheckoutIndex)
		return made({ words.checked_text(value) }, {})
	end
	function command.index()
		--: returns(OfGitCheckoutIndex)
		return made({ "--index" }, {})
	end
	function command.quiet()
		--: returns(OfGitCheckoutIndex)
		return made({ "--quiet" }, {})
	end
	function command.force()
		--: returns(OfGitCheckoutIndex)
		return made({ "--force" }, {})
	end
	function command.all()
		--: returns(OfGitCheckoutIndex)
		return made({ "--all" }, {})
	end
	function command.no_create()
		--: returns(OfGitCheckoutIndex)
		return made({ "--no-create" }, {})
	end
	function command.prefix(value)
		--: is(value, String)
		--: returns(OfGitCheckoutIndex)
		return made({ "--prefix=" .. words.checked_text(value) }, {  })
	end
	function command.stage(value)
		--: is(value, String)
		--: returns(OfGitCheckoutIndex)
		return made({ "--stage=" .. words.checked_text(value) }, {  })
	end
	function command.temp()
		--: returns(OfGitCheckoutIndex)
		return made({ "--temp" }, {})
	end
	function command.ignore_skip_worktree_bits()
		--: returns(OfGitCheckoutIndex)
		return made({ "--ignore-skip-worktree-bits" }, {})
	end
	function command.stdin()
		--: returns(OfGitCheckoutIndex)
		return made({ "--stdin" }, {})
	end
	function command.z()
		--: returns(OfGitCheckoutIndex)
		return made({ "-z" }, {})
	end
	M.checkout_index = command
end

--: OfGitCherry = { is = "git cherry", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCherry, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCherry)
		return { is = "git cherry", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCherry))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "cherry" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCherry)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCherry)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCherry)
		return made({ words.checked_text(value) }, {})
	end
	function command.v()
		--: returns(OfGitCherry)
		return made({ "-v" }, {})
	end
	M.cherry = command
end

--: OfGitCherryPick = { is = "git cherry-pick", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCherryPick, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCherryPick)
		return { is = "git cherry-pick", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCherryPick))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "cherry-pick" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCherryPick)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCherryPick)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCherryPick)
		return made({ words.checked_text(value) }, {})
	end
	function command.edit()
		--: returns(OfGitCherryPick)
		return made({ "--edit" }, {})
	end
	function command.edit_()
		--: returns(OfGitCherryPick)
		return made({ "--edit" }, {})
	end
	function command.cleanup(value)
		--: is(value, String)
		--: returns(OfGitCherryPick)
		return made({ "--cleanup=" .. words.checked_text(value) }, {  })
	end
	function command.x()
		--: returns(OfGitCherryPick)
		return made({ "-x" }, {})
	end
	function command.r()
		--: returns(OfGitCherryPick)
		return made({ "-r" }, {})
	end
	function command.mainline(value)
		--: is(value, Number)
		--: returns(OfGitCherryPick)
		return made({ "--mainline", words.text_from_number(value) }, {  })
	end
	function command.no_commit()
		--: returns(OfGitCherryPick)
		return made({ "--no-commit" }, {})
	end
	function command.signoff()
		--: returns(OfGitCherryPick)
		return made({ "--signoff" }, {})
	end
	function command.gpg_sign(value)
		--: is(value, Optional(String))
		--: returns(OfGitCherryPick)
		if value then return made({ "--gpg-sign=" .. words.checked_text(value) }, {  }) end return made({ "--gpg-sign" }, {})
	end
	function command.no_gpg_sign()
		--: returns(OfGitCherryPick)
		return made({ "--no-gpg-sign" }, {})
	end
	function command.ff()
		--: returns(OfGitCherryPick)
		return made({ "--ff" }, {})
	end
	function command.allow_empty()
		--: returns(OfGitCherryPick)
		return made({ "--allow-empty" }, {})
	end
	function command.allow_empty_message()
		--: returns(OfGitCherryPick)
		return made({ "--allow-empty-message" }, {})
	end
	function command.empty(value)
		--: is(value, OneOf("drop", "keep", "stop"))
		--: returns(OfGitCherryPick)
		return made({ "--empty=" .. value }, {  })
	end
	function command.keep_redundant_commits()
		--: returns(OfGitCherryPick)
		return made({ "--keep-redundant-commits" }, {})
	end
	function command.strategy(value)
		--: is(value, String)
		--: returns(OfGitCherryPick)
		return made({ "--strategy=" .. words.checked_text(value) }, {  })
	end
	function command.strategy_option(value)
		--: is(value, String)
		--: returns(OfGitCherryPick)
		return made({ "--strategy-option=" .. words.checked_text(value) }, {  })
	end
	function command.rerere_autoupdate()
		--: returns(OfGitCherryPick)
		return made({ "--rerere-autoupdate" }, {})
	end
	function command.no_rerere_autoupdate()
		--: returns(OfGitCherryPick)
		return made({ "--no-rerere-autoupdate" }, {})
	end
	function command.continue()
		--: returns(OfGitCherryPick)
		return made({ "--continue" }, {})
	end
	function command.skip()
		--: returns(OfGitCherryPick)
		return made({ "--skip" }, {})
	end
	function command.quit()
		--: returns(OfGitCherryPick)
		return made({ "--quit" }, {})
	end
	function command.abort()
		--: returns(OfGitCherryPick)
		return made({ "--abort" }, {})
	end
	M.cherry_pick = command
end

--: OfGitCitool = { is = "git citool", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCitool, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCitool)
		return { is = "git citool", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCitool))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "citool" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCitool)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCitool)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCitool)
		return made({ words.checked_text(value) }, {})
	end
	M.citool = command
end

--: OfGitClean = { is = "git clean", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitClean, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitClean)
		return { is = "git clean", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitClean))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "clean" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitClean)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitClean)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitClean)
		return made({ words.checked_text(value) }, {})
	end
	function command.d()
		--: returns(OfGitClean)
		return made({ "-d" }, {})
	end
	function command.force()
		--: returns(OfGitClean)
		return made({ "--force" }, {})
	end
	function command.interactive()
		--: returns(OfGitClean)
		return made({ "--interactive" }, {})
	end
	function command.dry_run()
		--: returns(OfGitClean)
		return made({ "--dry-run" }, {})
	end
	function command.quiet()
		--: returns(OfGitClean)
		return made({ "--quiet" }, {})
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfGitClean)
		return made({ "--exclude=" .. words.checked_text(value) }, {  })
	end
	function command.x()
		--: returns(OfGitClean)
		return made({ "-x" }, {})
	end
	function command.X()
		--: returns(OfGitClean)
		return made({ "-X" }, {})
	end
	M.clean = command
end

--: OfGitClone = { is = "git clone", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitClone)
		return { is = "git clone", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitClone))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "clone" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitClone)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ words.checked_text(value) }, {})
	end
	function command.local_()
		--: returns(OfGitClone)
		return made({ "--local" }, {})
	end
	function command.no_hardlinks()
		--: returns(OfGitClone)
		return made({ "--no-hardlinks" }, {})
	end
	function command.shared()
		--: returns(OfGitClone)
		return made({ "--shared" }, {})
	end
	function command.reference(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ "--reference=" .. words.checked_text(value) }, {  })
	end
	function command.reference_if_able(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ "--reference-if-able=" .. words.checked_text(value) }, {  })
	end
	function command.dissociate()
		--: returns(OfGitClone)
		return made({ "--dissociate" }, {})
	end
	function command.quiet()
		--: returns(OfGitClone)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfGitClone)
		return made({ "--verbose" }, {})
	end
	function command.progress()
		--: returns(OfGitClone)
		return made({ "--progress" }, {})
	end
	function command.server_option(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ "--server-option=" .. words.checked_text(value) }, {  })
	end
	function command.no_checkout()
		--: returns(OfGitClone)
		return made({ "--no-checkout" }, {})
	end
	function command.no_reject_shallow()
		--: returns(OfGitClone)
		return made({ "--no-reject-shallow" }, {})
	end
	function command.reject_shallow()
		--: returns(OfGitClone)
		return made({ "--reject-shallow" }, {})
	end
	function command.bare()
		--: returns(OfGitClone)
		return made({ "--bare" }, {})
	end
	function command.sparse()
		--: returns(OfGitClone)
		return made({ "--sparse" }, {})
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ "--filter=" .. words.checked_text(value) }, {  })
	end
	function command.also_filter_submodules()
		--: returns(OfGitClone)
		return made({ "--also-filter-submodules" }, {})
	end
	function command.mirror()
		--: returns(OfGitClone)
		return made({ "--mirror" }, {})
	end
	function command.origin(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ "--origin=" .. words.checked_text(value) }, {  })
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ "--branch=" .. words.checked_text(value) }, {  })
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.upload_pack(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ "--upload-pack=" .. words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, Place)
		--: returns(OfGitClone)
		return made({ "--template=" .. value.path }, { value })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ "--config=" .. words.checked_text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ "--depth=" .. words.checked_text(value) }, {  })
	end
	function command.shallow_since(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ "--shallow-since=" .. words.checked_text(value) }, {  })
	end
	function command.shallow_exclude(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ "--shallow-exclude=" .. words.checked_text(value) }, {  })
	end
	function command.single_branch()
		--: returns(OfGitClone)
		return made({ "--single-branch" }, {})
	end
	function command.no_single_branch()
		--: returns(OfGitClone)
		return made({ "--no-single-branch" }, {})
	end
	function command.tags()
		--: returns(OfGitClone)
		return made({ "--tags" }, {})
	end
	function command.no_tags()
		--: returns(OfGitClone)
		return made({ "--no-tags" }, {})
	end
	function command.recurse_submodules(value)
		--: is(value, Optional(String))
		--: returns(OfGitClone)
		if value then return made({ "--recurse-submodules=" .. words.checked_text(value) }, {  }) end return made({ "--recurse-submodules" }, {})
	end
	function command.shallow_submodules()
		--: returns(OfGitClone)
		return made({ "--shallow-submodules" }, {})
	end
	function command.no_shallow_submodules()
		--: returns(OfGitClone)
		return made({ "--no-shallow-submodules" }, {})
	end
	function command.remote_submodules()
		--: returns(OfGitClone)
		return made({ "--remote-submodules" }, {})
	end
	function command.no_remote_submodules()
		--: returns(OfGitClone)
		return made({ "--no-remote-submodules" }, {})
	end
	function command.separate_git_dir(value)
		--: is(value, Place)
		--: returns(OfGitClone)
		return made({ "--separate-git-dir=" .. value.path }, { value })
	end
	function command.ref_format(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ "--ref-format=" .. words.checked_text(value) }, {  })
	end
	function command.jobs(value)
		--: is(value, Number)
		--: returns(OfGitClone)
		return made({ "--jobs=" .. words.text_from_number(value) }, {  })
	end
	function command.bundle_uri(value)
		--: is(value, String)
		--: returns(OfGitClone)
		return made({ "--bundle-uri=" .. words.checked_text(value) }, {  })
	end
	M.clone = command
end

--: OfGitColumn = { is = "git column", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitColumn, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitColumn)
		return { is = "git column", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitColumn))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "column" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitColumn)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitColumn)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitColumn)
		return made({ words.checked_text(value) }, {})
	end
	function command.command(value)
		--: is(value, String)
		--: returns(OfGitColumn)
		return made({ "--command=" .. words.checked_text(value) }, {  })
	end
	function command.mode(value)
		--: is(value, String)
		--: returns(OfGitColumn)
		return made({ "--mode=" .. words.checked_text(value) }, {  })
	end
	function command.raw_mode(value)
		--: is(value, Number)
		--: returns(OfGitColumn)
		return made({ "--raw-mode=" .. words.text_from_number(value) }, {  })
	end
	function command.width(value)
		--: is(value, String)
		--: returns(OfGitColumn)
		return made({ "--width=" .. words.checked_text(value) }, {  })
	end
	function command.indent(value)
		--: is(value, String)
		--: returns(OfGitColumn)
		return made({ "--indent=" .. words.checked_text(value) }, {  })
	end
	function command.nl(value)
		--: is(value, String)
		--: returns(OfGitColumn)
		return made({ "--nl=" .. words.checked_text(value) }, {  })
	end
	function command.padding(value)
		--: is(value, Number)
		--: returns(OfGitColumn)
		return made({ "--padding=" .. words.text_from_number(value) }, {  })
	end
	M.column = command
end

--: OfGitCommit = { is = "git commit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCommit)
		return { is = "git commit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCommit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "commit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCommit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCommit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCommit)
		return made({ words.checked_text(value) }, {})
	end
	function command.interactive()
		--: returns(OfGitCommit)
		return made({ "--interactive" }, {})
	end
	function command.patch()
		--: returns(OfGitCommit)
		return made({ "--patch" }, {})
	end
	function command.all()
		--: returns(OfGitCommit)
		return made({ "--all" }, {})
	end
	function command.patch_()
		--: returns(OfGitCommit)
		return made({ "--patch" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfGitCommit)
		return made({ "--unified=" .. words.text_from_number(value) }, {  })
	end
	function command.inter_hunk_context(value)
		--: is(value, Number)
		--: returns(OfGitCommit)
		return made({ "--inter-hunk-context=" .. words.text_from_number(value) }, {  })
	end
	function command.reuse_message(value)
		--: is(value, String)
		--: returns(OfGitCommit)
		return made({ "--reuse-message=" .. words.checked_text(value) }, {  })
	end
	function command.reedit_message(value)
		--: is(value, String)
		--: returns(OfGitCommit)
		return made({ "--reedit-message=" .. words.checked_text(value) }, {  })
	end
	function command.fixup(value)
		--: is(value, String)
		--: returns(OfGitCommit)
		return made({ "--fixup=" .. words.checked_text(value) }, {  })
	end
	function command.squash(value)
		--: is(value, String)
		--: returns(OfGitCommit)
		return made({ "--squash=" .. words.checked_text(value) }, {  })
	end
	function command.reset_author()
		--: returns(OfGitCommit)
		return made({ "--reset-author" }, {})
	end
	function command.short()
		--: returns(OfGitCommit)
		return made({ "--short" }, {})
	end
	function command.branch()
		--: returns(OfGitCommit)
		return made({ "--branch" }, {})
	end
	function command.porcelain()
		--: returns(OfGitCommit)
		return made({ "--porcelain" }, {})
	end
	function command.long()
		--: returns(OfGitCommit)
		return made({ "--long" }, {})
	end
	function command.null()
		--: returns(OfGitCommit)
		return made({ "--null" }, {})
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfGitCommit)
		return made({ "--file=" .. value.path }, { value })
	end
	function command.author(value)
		--: is(value, String)
		--: returns(OfGitCommit)
		return made({ "--author=" .. words.checked_text(value) }, {  })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfGitCommit)
		return made({ "--date=" .. words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfGitCommit)
		return made({ "--message=" .. words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, Place)
		--: returns(OfGitCommit)
		return made({ "--template=" .. value.path }, { value })
	end
	function command.signoff()
		--: returns(OfGitCommit)
		return made({ "--signoff" }, {})
	end
	function command.no_signoff()
		--: returns(OfGitCommit)
		return made({ "--no-signoff" }, {})
	end
	function command.trailer(value)
		--: is(value, String)
		--: returns(OfGitCommit)
		return made({ "--trailer", words.checked_text(value) }, {  })
	end
	function command.verify()
		--: returns(OfGitCommit)
		return made({ "--verify" }, {})
	end
	function command.no_verify()
		--: returns(OfGitCommit)
		return made({ "--no-verify" }, {})
	end
	function command.allow_empty()
		--: returns(OfGitCommit)
		return made({ "--allow-empty" }, {})
	end
	function command.allow_empty_message()
		--: returns(OfGitCommit)
		return made({ "--allow-empty-message" }, {})
	end
	function command.cleanup(value)
		--: is(value, String)
		--: returns(OfGitCommit)
		return made({ "--cleanup=" .. words.checked_text(value) }, {  })
	end
	function command.edit()
		--: returns(OfGitCommit)
		return made({ "--edit" }, {})
	end
	function command.no_edit()
		--: returns(OfGitCommit)
		return made({ "--no-edit" }, {})
	end
	function command.amend()
		--: returns(OfGitCommit)
		return made({ "--amend" }, {})
	end
	function command.no_post_rewrite()
		--: returns(OfGitCommit)
		return made({ "--no-post-rewrite" }, {})
	end
	function command.include()
		--: returns(OfGitCommit)
		return made({ "--include" }, {})
	end
	function command.only()
		--: returns(OfGitCommit)
		return made({ "--only" }, {})
	end
	function command.pathspec_from_file(value)
		--: is(value, Place)
		--: returns(OfGitCommit)
		return made({ "--pathspec-from-file=" .. value.path }, { value })
	end
	function command.pathspec_file_nul()
		--: returns(OfGitCommit)
		return made({ "--pathspec-file-nul" }, {})
	end
	function command.untracked_files(value)
		--: is(value, Optional(String))
		--: returns(OfGitCommit)
		if value then return made({ "--untracked-files=" .. words.checked_text(value) }, {  }) end return made({ "--untracked-files" }, {})
	end
	function command.verbose()
		--: returns(OfGitCommit)
		return made({ "--verbose" }, {})
	end
	function command.quiet()
		--: returns(OfGitCommit)
		return made({ "--quiet" }, {})
	end
	function command.dry_run()
		--: returns(OfGitCommit)
		return made({ "--dry-run" }, {})
	end
	function command.status()
		--: returns(OfGitCommit)
		return made({ "--status" }, {})
	end
	function command.no_status()
		--: returns(OfGitCommit)
		return made({ "--no-status" }, {})
	end
	function command.gpg_sign(value)
		--: is(value, Optional(String))
		--: returns(OfGitCommit)
		if value then return made({ "--gpg-sign=" .. words.checked_text(value) }, {  }) end return made({ "--gpg-sign" }, {})
	end
	function command.no_gpg_sign()
		--: returns(OfGitCommit)
		return made({ "--no-gpg-sign" }, {})
	end
	M.commit = command
end

--: OfGitCommitGraph = { is = "git commit-graph", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCommitGraph, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCommitGraph)
		return { is = "git commit-graph", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCommitGraph))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "commit-graph" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCommitGraph)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCommitGraph)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCommitGraph)
		return made({ words.checked_text(value) }, {})
	end
	function command.shallow()
		--: returns(OfGitCommitGraph)
		return made({ "--shallow" }, {})
	end
	function command.append()
		--: returns(OfGitCommitGraph)
		return made({ "--append" }, {})
	end
	function command.object_dir(value)
		--: is(value, Place)
		--: returns(OfGitCommitGraph)
		return made({ "--object-dir", value.path }, { value })
	end
	function command.progress()
		--: returns(OfGitCommitGraph)
		return made({ "--progress" }, {})
	end
	function command.no_progress()
		--: returns(OfGitCommitGraph)
		return made({ "--no-progress" }, {})
	end
	M.commit_graph = command
end

--: OfGitCommitGraphVerify = { is = "git commit-graph verify", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCommitGraphVerify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCommitGraphVerify)
		return { is = "git commit-graph verify", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCommitGraphVerify))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "commit-graph", "verify" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCommitGraphVerify)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCommitGraphVerify)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCommitGraphVerify)
		return made({ words.checked_text(value) }, {})
	end
	M.commit_graph_verify = command
end

--: OfGitCommitGraphWrite = { is = "git commit-graph write", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCommitGraphWrite, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCommitGraphWrite)
		return { is = "git commit-graph write", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCommitGraphWrite))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "commit-graph", "write" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCommitGraphWrite)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCommitGraphWrite)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCommitGraphWrite)
		return made({ words.checked_text(value) }, {})
	end
	M.commit_graph_write = command
end

--: OfGitCommitTree = { is = "git commit-tree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCommitTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCommitTree)
		return { is = "git commit-tree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCommitTree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "commit-tree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCommitTree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCommitTree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCommitTree)
		return made({ words.checked_text(value) }, {})
	end
	function command.p(value)
		--: is(value, String)
		--: returns(OfGitCommitTree)
		return made({ "-p", words.checked_text(value) }, {  })
	end
	function command.m(value)
		--: is(value, String)
		--: returns(OfGitCommitTree)
		return made({ "-m", words.checked_text(value) }, {  })
	end
	function command.F(value)
		--: is(value, Place)
		--: returns(OfGitCommitTree)
		return made({ "-F", value.path }, { value })
	end
	function command.gpg_sign(value)
		--: is(value, Optional(String))
		--: returns(OfGitCommitTree)
		if value then return made({ "--gpg-sign=" .. words.checked_text(value) }, {  }) end return made({ "--gpg-sign" }, {})
	end
	function command.no_gpg_sign()
		--: returns(OfGitCommitTree)
		return made({ "--no-gpg-sign" }, {})
	end
	M.commit_tree = command
end

--: OfGitConfig = { is = "git config", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitConfig)
		return { is = "git config", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitConfig))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "config" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitConfig)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitConfig)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitConfig)
		return made({ words.checked_text(value) }, {})
	end
	function command.replace_all()
		--: returns(OfGitConfig)
		return made({ "--replace-all" }, {})
	end
	function command.append()
		--: returns(OfGitConfig)
		return made({ "--append" }, {})
	end
	function command.comment(value)
		--: is(value, String)
		--: returns(OfGitConfig)
		return made({ "--comment", words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfGitConfig)
		return made({ "--all" }, {})
	end
	function command.regexp()
		--: returns(OfGitConfig)
		return made({ "--regexp" }, {})
	end
	function command.url(value)
		--: is(value, String)
		--: returns(OfGitConfig)
		return made({ "--url=" .. words.checked_text(value) }, {  })
	end
	function command.global()
		--: returns(OfGitConfig)
		return made({ "--global" }, {})
	end
	function command.system()
		--: returns(OfGitConfig)
		return made({ "--system" }, {})
	end
	function command.local_()
		--: returns(OfGitConfig)
		return made({ "--local" }, {})
	end
	function command.worktree()
		--: returns(OfGitConfig)
		return made({ "--worktree" }, {})
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfGitConfig)
		return made({ "--file", value.path }, { value })
	end
	function command.blob(value)
		--: is(value, String)
		--: returns(OfGitConfig)
		return made({ "--blob", words.checked_text(value) }, {  })
	end
	function command.value(value)
		--: is(value, String)
		--: returns(OfGitConfig)
		return made({ "--value=" .. words.checked_text(value) }, {  })
	end
	function command.no_value()
		--: returns(OfGitConfig)
		return made({ "--no-value" }, {})
	end
	function command.fixed_value()
		--: returns(OfGitConfig)
		return made({ "--fixed-value" }, {})
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfGitConfig)
		return made({ "--type", words.checked_text(value) }, {  })
	end
	function command.bool()
		--: returns(OfGitConfig)
		return made({ "--bool" }, {})
	end
	function command.int()
		--: returns(OfGitConfig)
		return made({ "--int" }, {})
	end
	function command.bool_or_int()
		--: returns(OfGitConfig)
		return made({ "--bool-or-int" }, {})
	end
	function command.path_()
		--: returns(OfGitConfig)
		return made({ "--path" }, {})
	end
	function command.expiry_date()
		--: returns(OfGitConfig)
		return made({ "--expiry-date" }, {})
	end
	function command.no_type()
		--: returns(OfGitConfig)
		return made({ "--no-type" }, {})
	end
	function command.null()
		--: returns(OfGitConfig)
		return made({ "--null" }, {})
	end
	function command.name_only()
		--: returns(OfGitConfig)
		return made({ "--name-only" }, {})
	end
	function command.show_names()
		--: returns(OfGitConfig)
		return made({ "--show-names" }, {})
	end
	function command.no_show_names()
		--: returns(OfGitConfig)
		return made({ "--no-show-names" }, {})
	end
	function command.show_origin()
		--: returns(OfGitConfig)
		return made({ "--show-origin" }, {})
	end
	function command.show_scope()
		--: returns(OfGitConfig)
		return made({ "--show-scope" }, {})
	end
	function command.get_colorbool(values)
		--: is(values, List(String))
		--: returns(OfGitConfig)
		local list = { "--get-colorbool" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.includes()
		--: returns(OfGitConfig)
		return made({ "--includes" }, {})
	end
	function command.no_includes()
		--: returns(OfGitConfig)
		return made({ "--no-includes" }, {})
	end
	function command.default(value)
		--: is(value, String)
		--: returns(OfGitConfig)
		return made({ "--default", words.checked_text(value) }, {  })
	end
	function command.list()
		--: returns(OfGitConfig)
		return made({ "--list" }, {})
	end
	function command.get(values)
		--: is(values, List(String))
		--: returns(OfGitConfig)
		local list = { "--get" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.get_all(values)
		--: is(values, List(String))
		--: returns(OfGitConfig)
		local list = { "--get-all" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.get_regexp(value)
		--: is(value, String)
		--: returns(OfGitConfig)
		return made({ "--get-regexp", words.checked_text(value) }, {  })
	end
	function command.get_urlmatch(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGitConfig)
		return made({ "--get-urlmatch", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.get_color(values)
		--: is(values, List(String))
		--: returns(OfGitConfig)
		local list = { "--get-color" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.add(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGitConfig)
		return made({ "--add", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.unset(values)
		--: is(values, List(String))
		--: returns(OfGitConfig)
		local list = { "--unset" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.unset_all(values)
		--: is(values, List(String))
		--: returns(OfGitConfig)
		local list = { "--unset-all" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.rename_section(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGitConfig)
		return made({ "--rename-section", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.remove_section(value)
		--: is(value, String)
		--: returns(OfGitConfig)
		return made({ "--remove-section", words.checked_text(value) }, {  })
	end
	function command.edit()
		--: returns(OfGitConfig)
		return made({ "--edit" }, {})
	end
	M.config = command
end

--: OfGitConfigConfig = { is = "git config config", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitConfigConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitConfigConfig)
		return { is = "git config config", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitConfigConfig))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "config", "config" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitConfigConfig)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitConfigConfig)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitConfigConfig)
		return made({ words.checked_text(value) }, {})
	end
	M.config_config = command
end

--: OfGitCountObjects = { is = "git count-objects", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCountObjects, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCountObjects)
		return { is = "git count-objects", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCountObjects))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "count-objects" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCountObjects)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCountObjects)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCountObjects)
		return made({ words.checked_text(value) }, {})
	end
	function command.human_readable()
		--: returns(OfGitCountObjects)
		return made({ "--human-readable" }, {})
	end
	function command.verbose()
		--: returns(OfGitCountObjects)
		return made({ "--verbose" }, {})
	end
	function command.human_readable_()
		--: returns(OfGitCountObjects)
		return made({ "--human-readable" }, {})
	end
	M.count_objects = command
end

--: OfGitCvsexportcommit = { is = "git cvsexportcommit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCvsexportcommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCvsexportcommit)
		return { is = "git cvsexportcommit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCvsexportcommit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "cvsexportcommit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCvsexportcommit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCvsexportcommit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCvsexportcommit)
		return made({ words.checked_text(value) }, {})
	end
	function command.h()
		--: returns(OfGitCvsexportcommit)
		return made({ "-h" }, {})
	end
	function command.c()
		--: returns(OfGitCvsexportcommit)
		return made({ "-c" }, {})
	end
	function command.p()
		--: returns(OfGitCvsexportcommit)
		return made({ "-p" }, {})
	end
	function command.a()
		--: returns(OfGitCvsexportcommit)
		return made({ "-a" }, {})
	end
	function command.d(value)
		--: is(value, String)
		--: returns(OfGitCvsexportcommit)
		return made({ "-d", words.checked_text(value) }, {  })
	end
	function command.f()
		--: returns(OfGitCvsexportcommit)
		return made({ "-f" }, {})
	end
	function command.P()
		--: returns(OfGitCvsexportcommit)
		return made({ "-P" }, {})
	end
	function command.m()
		--: returns(OfGitCvsexportcommit)
		return made({ "-m" }, {})
	end
	function command.u()
		--: returns(OfGitCvsexportcommit)
		return made({ "-u" }, {})
	end
	function command.k()
		--: returns(OfGitCvsexportcommit)
		return made({ "-k" }, {})
	end
	function command.w()
		--: returns(OfGitCvsexportcommit)
		return made({ "-w" }, {})
	end
	function command.W()
		--: returns(OfGitCvsexportcommit)
		return made({ "-W" }, {})
	end
	function command.v()
		--: returns(OfGitCvsexportcommit)
		return made({ "-v" }, {})
	end
	M.cvsexportcommit = command
end

--: OfGitCvsimport = { is = "git cvsimport", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitCvsimport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitCvsimport)
		return { is = "git cvsimport", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitCvsimport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "cvsimport" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitCvsimport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitCvsimport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitCvsimport)
		return made({ words.checked_text(value) }, {})
	end
	function command.v()
		--: returns(OfGitCvsimport)
		return made({ "-v" }, {})
	end
	function command.d(value)
		--: is(value, String)
		--: returns(OfGitCvsimport)
		return made({ "-d", words.checked_text(value) }, {  })
	end
	function command.C(value)
		--: is(value, Place)
		--: returns(OfGitCvsimport)
		return made({ "-C", value.path }, { value })
	end
	function command.r(value)
		--: is(value, String)
		--: returns(OfGitCvsimport)
		return made({ "-r", words.checked_text(value) }, {  })
	end
	function command.o(value)
		--: is(value, String)
		--: returns(OfGitCvsimport)
		return made({ "-o", words.checked_text(value) }, {  })
	end
	function command.i()
		--: returns(OfGitCvsimport)
		return made({ "-i" }, {})
	end
	function command.k()
		--: returns(OfGitCvsimport)
		return made({ "-k" }, {})
	end
	function command.u()
		--: returns(OfGitCvsimport)
		return made({ "-u" }, {})
	end
	function command.s(value)
		--: is(value, String)
		--: returns(OfGitCvsimport)
		return made({ "-s", words.checked_text(value) }, {  })
	end
	function command.p(value)
		--: is(value, String)
		--: returns(OfGitCvsimport)
		return made({ "-p", words.checked_text(value) }, {  })
	end
	function command.z(value)
		--: is(value, String)
		--: returns(OfGitCvsimport)
		return made({ "-z", words.checked_text(value) }, {  })
	end
	function command.P(value)
		--: is(value, Place)
		--: returns(OfGitCvsimport)
		return made({ "-P", value.path }, { value })
	end
	function command.m()
		--: returns(OfGitCvsimport)
		return made({ "-m" }, {})
	end
	function command.M(value)
		--: is(value, String)
		--: returns(OfGitCvsimport)
		return made({ "-M", words.checked_text(value) }, {  })
	end
	function command.S(value)
		--: is(value, String)
		--: returns(OfGitCvsimport)
		return made({ "-S", words.checked_text(value) }, {  })
	end
	function command.a()
		--: returns(OfGitCvsimport)
		return made({ "-a" }, {})
	end
	function command.L(value)
		--: is(value, String)
		--: returns(OfGitCvsimport)
		return made({ "-L", words.checked_text(value) }, {  })
	end
	function command.A(value)
		--: is(value, Place)
		--: returns(OfGitCvsimport)
		return made({ "-A", value.path }, { value })
	end
	function command.R()
		--: returns(OfGitCvsimport)
		return made({ "-R" }, {})
	end
	function command.h()
		--: returns(OfGitCvsimport)
		return made({ "-h" }, {})
	end
	M.cvsimport = command
end

--: OfGitDaemon = { is = "git daemon", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitDaemon, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitDaemon)
		return { is = "git daemon", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitDaemon))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "daemon" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitDaemon)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitDaemon)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitDaemon)
		return made({ words.checked_text(value) }, {})
	end
	function command.strict_paths()
		--: returns(OfGitDaemon)
		return made({ "--strict-paths" }, {})
	end
	function command.base_path(value)
		--: is(value, Place)
		--: returns(OfGitDaemon)
		return made({ "--base-path=" .. value.path }, { value })
	end
	function command.base_path_relaxed()
		--: returns(OfGitDaemon)
		return made({ "--base-path-relaxed" }, {})
	end
	function command.interpolated_path(value)
		--: is(value, String)
		--: returns(OfGitDaemon)
		return made({ "--interpolated-path=" .. words.checked_text(value) }, {  })
	end
	function command.export_all()
		--: returns(OfGitDaemon)
		return made({ "--export-all" }, {})
	end
	function command.inetd()
		--: returns(OfGitDaemon)
		return made({ "--inetd" }, {})
	end
	function command.listen(value)
		--: is(value, String)
		--: returns(OfGitDaemon)
		return made({ "--listen=" .. words.checked_text(value) }, {  })
	end
	function command.port(value)
		--: is(value, Number)
		--: returns(OfGitDaemon)
		return made({ "--port=" .. words.text_from_number(value) }, {  })
	end
	function command.init_timeout(value)
		--: is(value, Number)
		--: returns(OfGitDaemon)
		return made({ "--init-timeout=" .. words.text_from_number(value) }, {  })
	end
	function command.timeout(value)
		--: is(value, Number)
		--: returns(OfGitDaemon)
		return made({ "--timeout=" .. words.text_from_number(value) }, {  })
	end
	function command.max_connections(value)
		--: is(value, Number)
		--: returns(OfGitDaemon)
		return made({ "--max-connections=" .. words.text_from_number(value) }, {  })
	end
	function command.syslog()
		--: returns(OfGitDaemon)
		return made({ "--syslog" }, {})
	end
	function command.log_destination(value)
		--: is(value, String)
		--: returns(OfGitDaemon)
		return made({ "--log-destination=" .. words.checked_text(value) }, {  })
	end
	function command.user_path()
		--: returns(OfGitDaemon)
		return made({ "--user-path" }, {})
	end
	function command.user_path_(value)
		--: is(value, Place)
		--: returns(OfGitDaemon)
		return made({ "--user-path=" .. value.path }, { value })
	end
	function command.verbose()
		--: returns(OfGitDaemon)
		return made({ "--verbose" }, {})
	end
	function command.reuseaddr()
		--: returns(OfGitDaemon)
		return made({ "--reuseaddr" }, {})
	end
	function command.detach()
		--: returns(OfGitDaemon)
		return made({ "--detach" }, {})
	end
	function command.pid_file(value)
		--: is(value, Place)
		--: returns(OfGitDaemon)
		return made({ "--pid-file=" .. value.path }, { value })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfGitDaemon)
		return made({ "--user=" .. words.checked_text(value) }, {  })
	end
	function command.group(value)
		--: is(value, String)
		--: returns(OfGitDaemon)
		return made({ "--group=" .. words.checked_text(value) }, {  })
	end
	function command.enable(value)
		--: is(value, String)
		--: returns(OfGitDaemon)
		return made({ "--enable=" .. words.checked_text(value) }, {  })
	end
	function command.disable(value)
		--: is(value, String)
		--: returns(OfGitDaemon)
		return made({ "--disable=" .. words.checked_text(value) }, {  })
	end
	function command.allow_override(value)
		--: is(value, String)
		--: returns(OfGitDaemon)
		return made({ "--allow-override=" .. words.checked_text(value) }, {  })
	end
	function command.forbid_override(value)
		--: is(value, String)
		--: returns(OfGitDaemon)
		return made({ "--forbid-override=" .. words.checked_text(value) }, {  })
	end
	function command.informative_errors()
		--: returns(OfGitDaemon)
		return made({ "--informative-errors" }, {})
	end
	function command.no_informative_errors()
		--: returns(OfGitDaemon)
		return made({ "--no-informative-errors" }, {})
	end
	function command.access_hook(value)
		--: is(value, Place)
		--: returns(OfGitDaemon)
		return made({ "--access-hook=" .. value.path }, { value })
	end
	M.daemon = command
end

--: OfGitDescribe = { is = "git describe", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitDescribe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitDescribe)
		return { is = "git describe", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitDescribe))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "describe" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitDescribe)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitDescribe)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitDescribe)
		return made({ words.checked_text(value) }, {})
	end
	function command.dirty(value)
		--: is(value, Optional(String))
		--: returns(OfGitDescribe)
		if value then return made({ "--dirty=" .. words.checked_text(value) }, {  }) end return made({ "--dirty" }, {})
	end
	function command.broken(value)
		--: is(value, Optional(String))
		--: returns(OfGitDescribe)
		if value then return made({ "--broken=" .. words.checked_text(value) }, {  }) end return made({ "--broken" }, {})
	end
	function command.all()
		--: returns(OfGitDescribe)
		return made({ "--all" }, {})
	end
	function command.tags()
		--: returns(OfGitDescribe)
		return made({ "--tags" }, {})
	end
	function command.contains()
		--: returns(OfGitDescribe)
		return made({ "--contains" }, {})
	end
	function command.abbrev(value)
		--: is(value, Number)
		--: returns(OfGitDescribe)
		return made({ "--abbrev=" .. words.text_from_number(value) }, {  })
	end
	function command.candidates(value)
		--: is(value, Number)
		--: returns(OfGitDescribe)
		return made({ "--candidates=" .. words.text_from_number(value) }, {  })
	end
	function command.exact_match()
		--: returns(OfGitDescribe)
		return made({ "--exact-match" }, {})
	end
	function command.debug()
		--: returns(OfGitDescribe)
		return made({ "--debug" }, {})
	end
	function command.long()
		--: returns(OfGitDescribe)
		return made({ "--long" }, {})
	end
	function command.match(value)
		--: is(value, String)
		--: returns(OfGitDescribe)
		return made({ "--match", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfGitDescribe)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.always()
		--: returns(OfGitDescribe)
		return made({ "--always" }, {})
	end
	function command.first_parent()
		--: returns(OfGitDescribe)
		return made({ "--first-parent" }, {})
	end
	M.describe = command
end

--: OfGitDiagnose = { is = "git diagnose", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitDiagnose, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitDiagnose)
		return { is = "git diagnose", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitDiagnose))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "diagnose" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitDiagnose)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitDiagnose)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitDiagnose)
		return made({ words.checked_text(value) }, {})
	end
	function command.output_directory()
		--: returns(OfGitDiagnose)
		return made({ "--output-directory" }, {})
	end
	function command.suffix()
		--: returns(OfGitDiagnose)
		return made({ "--suffix" }, {})
	end
	function command.output_directory_(value)
		--: is(value, Place)
		--: returns(OfGitDiagnose)
		return made({ "--output-directory", value.path }, { value })
	end
	function command.suffix_(value)
		--: is(value, String)
		--: returns(OfGitDiagnose)
		return made({ "--suffix", words.checked_text(value) }, {  })
	end
	function command.mode(value)
		--: is(value, OneOf("stats", "all"))
		--: returns(OfGitDiagnose)
		return made({ "--mode=" .. value }, {  })
	end
	M.diagnose = command
end

--: OfGitDiff = { is = "git diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitDiff)
		return { is = "git diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.cached()
		--: returns(OfGitDiff)
		return made({ "--cached" }, {})
	end
	function command.merge_base()
		--: returns(OfGitDiff)
		return made({ "--merge-base" }, {})
	end
	function command.no_index()
		--: returns(OfGitDiff)
		return made({ "--no-index" }, {})
	end
	function command.patch()
		--: returns(OfGitDiff)
		return made({ "--patch" }, {})
	end
	function command.no_patch()
		--: returns(OfGitDiff)
		return made({ "--no-patch" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfGitDiff)
		return made({ "--unified=" .. words.text_from_number(value) }, {  })
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfGitDiff)
		return made({ "--output=" .. value.path }, { value })
	end
	function command.output_indicator_new(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "--output-indicator-new=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_old(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "--output-indicator-old=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_context(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "--output-indicator-context=" .. words.checked_text(value) }, {  })
	end
	function command.raw_()
		--: returns(OfGitDiff)
		return made({ "--raw" }, {})
	end
	function command.patch_with_raw()
		--: returns(OfGitDiff)
		return made({ "--patch-with-raw" }, {})
	end
	function command.indent_heuristic()
		--: returns(OfGitDiff)
		return made({ "--indent-heuristic" }, {})
	end
	function command.no_indent_heuristic()
		--: returns(OfGitDiff)
		return made({ "--no-indent-heuristic" }, {})
	end
	function command.minimal()
		--: returns(OfGitDiff)
		return made({ "--minimal" }, {})
	end
	function command.patience()
		--: returns(OfGitDiff)
		return made({ "--patience" }, {})
	end
	function command.histogram()
		--: returns(OfGitDiff)
		return made({ "--histogram" }, {})
	end
	function command.anchored(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "--anchored=" .. words.checked_text(value) }, {  })
	end
	function command.diff_algorithm(value)
		--: is(value, OneOf("patience", "minimal", "histogram", "myers"))
		--: returns(OfGitDiff)
		return made({ "--diff-algorithm=" .. value }, {  })
	end
	function command.stat(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiff)
		if value then return made({ "--stat=" .. words.checked_text(value) }, {  }) end return made({ "--stat" }, {})
	end
	function command.compact_summary()
		--: returns(OfGitDiff)
		return made({ "--compact-summary" }, {})
	end
	function command.numstat()
		--: returns(OfGitDiff)
		return made({ "--numstat" }, {})
	end
	function command.shortstat()
		--: returns(OfGitDiff)
		return made({ "--shortstat" }, {})
	end
	function command.dirstat(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiff)
		if value then return made({ "--dirstat=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat" }, {})
	end
	function command.cumulative()
		--: returns(OfGitDiff)
		return made({ "--cumulative" }, {})
	end
	function command.dirstat_by_file(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiff)
		if value then return made({ "--dirstat-by-file=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat-by-file" }, {})
	end
	function command.summary()
		--: returns(OfGitDiff)
		return made({ "--summary" }, {})
	end
	function command.patch_with_stat()
		--: returns(OfGitDiff)
		return made({ "--patch-with-stat" }, {})
	end
	function command.z()
		--: returns(OfGitDiff)
		return made({ "-z" }, {})
	end
	function command.name_only()
		--: returns(OfGitDiff)
		return made({ "--name-only" }, {})
	end
	function command.name_status()
		--: returns(OfGitDiff)
		return made({ "--name-status" }, {})
	end
	function command.submodule(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiff)
		if value then return made({ "--submodule=" .. words.checked_text(value) }, {  }) end return made({ "--submodule" }, {})
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiff)
		if value then return made({ "--color=" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.no_color()
		--: returns(OfGitDiff)
		return made({ "--no-color" }, {})
	end
	function command.color_moved(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiff)
		if value then return made({ "--color-moved=" .. words.checked_text(value) }, {  }) end return made({ "--color-moved" }, {})
	end
	function command.no_color_moved()
		--: returns(OfGitDiff)
		return made({ "--no-color-moved" }, {})
	end
	function command.color_moved_ws(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "--color-moved-ws=" .. words.checked_text(value) }, {  })
	end
	function command.no_color_moved_ws()
		--: returns(OfGitDiff)
		return made({ "--no-color-moved-ws" }, {})
	end
	function command.word_diff(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiff)
		if value then return made({ "--word-diff=" .. words.checked_text(value) }, {  }) end return made({ "--word-diff" }, {})
	end
	function command.word_diff_regex(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "--word-diff-regex=" .. words.checked_text(value) }, {  })
	end
	function command.color_words(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiff)
		if value then return made({ "--color-words=" .. words.checked_text(value) }, {  }) end return made({ "--color-words" }, {})
	end
	function command.no_renames()
		--: returns(OfGitDiff)
		return made({ "--no-renames" }, {})
	end
	function command.rename_empty()
		--: returns(OfGitDiff)
		return made({ "--rename-empty" }, {})
	end
	function command.no_rename_empty()
		--: returns(OfGitDiff)
		return made({ "--no-rename-empty" }, {})
	end
	function command.check()
		--: returns(OfGitDiff)
		return made({ "--check" }, {})
	end
	function command.ws_error_highlight(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "--ws-error-highlight=" .. words.checked_text(value) }, {  })
	end
	function command.full_index()
		--: returns(OfGitDiff)
		return made({ "--full-index" }, {})
	end
	function command.binary()
		--: returns(OfGitDiff)
		return made({ "--binary" }, {})
	end
	function command.abbrev(value)
		--: is(value, Optional(Number))
		--: returns(OfGitDiff)
		if value then return made({ "--abbrev=" .. words.text_from_number(value) }, {  }) end return made({ "--abbrev" }, {})
	end
	function command.break_rewrites(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiff)
		if value then return made({ "--break-rewrites=" .. words.checked_text(value) }, {  }) end return made({ "--break-rewrites" }, {})
	end
	function command.find_renames(value)
		--: is(value, Optional(Number))
		--: returns(OfGitDiff)
		if value then return made({ "--find-renames=" .. words.text_from_number(value) }, {  }) end return made({ "--find-renames" }, {})
	end
	function command.find_copies(value)
		--: is(value, Optional(Number))
		--: returns(OfGitDiff)
		if value then return made({ "--find-copies=" .. words.text_from_number(value) }, {  }) end return made({ "--find-copies" }, {})
	end
	function command.find_copies_harder()
		--: returns(OfGitDiff)
		return made({ "--find-copies-harder" }, {})
	end
	function command.irreversible_delete()
		--: returns(OfGitDiff)
		return made({ "--irreversible-delete" }, {})
	end
	function command.l(value)
		--: is(value, Number)
		--: returns(OfGitDiff)
		return made({ "-l" .. words.text_from_number(value) }, {  })
	end
	function command.diff_filter(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiff)
		if value then return made({ "--diff-filter=" .. words.checked_text(value) }, {  }) end return made({ "--diff-filter" }, {})
	end
	function command.S(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "-S" .. words.checked_text(value) }, {  })
	end
	function command.G(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "-G" .. words.checked_text(value) }, {  })
	end
	function command.find_object(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "--find-object=" .. words.checked_text(value) }, {  })
	end
	function command.pickaxe_all()
		--: returns(OfGitDiff)
		return made({ "--pickaxe-all" }, {})
	end
	function command.pickaxe_regex()
		--: returns(OfGitDiff)
		return made({ "--pickaxe-regex" }, {})
	end
	function command.O(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "-O" .. words.checked_text(value) }, {  })
	end
	function command.skip_to(value)
		--: is(value, Place)
		--: returns(OfGitDiff)
		return made({ "--skip-to=" .. value.path }, { value })
	end
	function command.rotate_to(value)
		--: is(value, Place)
		--: returns(OfGitDiff)
		return made({ "--rotate-to=" .. value.path }, { value })
	end
	function command.R()
		--: returns(OfGitDiff)
		return made({ "-R" }, {})
	end
	function command.relative(value)
		--: is(value, Optional(Place))
		--: returns(OfGitDiff)
		if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {})
	end
	function command.no_relative()
		--: returns(OfGitDiff)
		return made({ "--no-relative" }, {})
	end
	function command.text_()
		--: returns(OfGitDiff)
		return made({ "--text" }, {})
	end
	function command.ignore_cr_at_eol()
		--: returns(OfGitDiff)
		return made({ "--ignore-cr-at-eol" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfGitDiff)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfGitDiff)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfGitDiff)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfGitDiff)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_matching_lines(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "--ignore-matching-lines=" .. words.checked_text(value) }, {  })
	end
	function command.inter_hunk_context(value)
		--: is(value, Number)
		--: returns(OfGitDiff)
		return made({ "--inter-hunk-context=" .. words.text_from_number(value) }, {  })
	end
	function command.function_context()
		--: returns(OfGitDiff)
		return made({ "--function-context" }, {})
	end
	function command.exit_code()
		--: returns(OfGitDiff)
		return made({ "--exit-code" }, {})
	end
	function command.quiet()
		--: returns(OfGitDiff)
		return made({ "--quiet" }, {})
	end
	function command.ext_diff()
		--: returns(OfGitDiff)
		return made({ "--ext-diff" }, {})
	end
	function command.no_ext_diff()
		--: returns(OfGitDiff)
		return made({ "--no-ext-diff" }, {})
	end
	function command.textconv()
		--: returns(OfGitDiff)
		return made({ "--textconv" }, {})
	end
	function command.no_textconv()
		--: returns(OfGitDiff)
		return made({ "--no-textconv" }, {})
	end
	function command.ignore_submodules(value)
		--: is(value, Optional(OneOf("none", "untracked", "dirty", "all")))
		--: returns(OfGitDiff)
		if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {})
	end
	function command.src_prefix(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "--src-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.dst_prefix(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "--dst-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.no_prefix()
		--: returns(OfGitDiff)
		return made({ "--no-prefix" }, {})
	end
	function command.default_prefix()
		--: returns(OfGitDiff)
		return made({ "--default-prefix" }, {})
	end
	function command.line_prefix(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "--line-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.ita_invisible_in_index()
		--: returns(OfGitDiff)
		return made({ "--ita-invisible-in-index" }, {})
	end
	function command.max_depth(value)
		--: is(value, String)
		--: returns(OfGitDiff)
		return made({ "--max-depth=" .. words.checked_text(value) }, {  })
	end
	function command.base()
		--: returns(OfGitDiff)
		return made({ "--base" }, {})
	end
	function command.ours()
		--: returns(OfGitDiff)
		return made({ "--ours" }, {})
	end
	function command.theirs()
		--: returns(OfGitDiff)
		return made({ "--theirs" }, {})
	end
	function command._0()
		--: returns(OfGitDiff)
		return made({ "-0" }, {})
	end
	M.diff = command
end

--: OfGitDiffDiff = { is = "git diff diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitDiffDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitDiffDiff)
		return { is = "git diff diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitDiffDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "diff", "diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitDiffDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitDiffDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitDiffDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.no_index()
		--: returns(OfGitDiffDiff)
		return made({ "--no-index" }, {})
	end
	function command.cached()
		--: returns(OfGitDiffDiff)
		return made({ "--cached" }, {})
	end
	function command.merge_base()
		--: returns(OfGitDiffDiff)
		return made({ "--merge-base" }, {})
	end
	M.diff_diff = command
end

--: OfGitDiffFiles = { is = "git diff-files", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitDiffFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitDiffFiles)
		return { is = "git diff-files", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitDiffFiles))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "diff-files" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitDiffFiles)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ words.checked_text(value) }, {})
	end
	function command._0()
		--: returns(OfGitDiffFiles)
		return made({ "-0" }, {})
	end
	function command._2()
		--: returns(OfGitDiffFiles)
		return made({ "-2" }, {})
	end
	function command._3()
		--: returns(OfGitDiffFiles)
		return made({ "-3" }, {})
	end
	function command.cc()
		--: returns(OfGitDiffFiles)
		return made({ "--cc" }, {})
	end
	function command.patch()
		--: returns(OfGitDiffFiles)
		return made({ "--patch" }, {})
	end
	function command.no_patch()
		--: returns(OfGitDiffFiles)
		return made({ "--no-patch" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfGitDiffFiles)
		return made({ "--unified=" .. words.text_from_number(value) }, {  })
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfGitDiffFiles)
		return made({ "--output=" .. value.path }, { value })
	end
	function command.output_indicator_new(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "--output-indicator-new=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_old(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "--output-indicator-old=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_context(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "--output-indicator-context=" .. words.checked_text(value) }, {  })
	end
	function command.raw_()
		--: returns(OfGitDiffFiles)
		return made({ "--raw" }, {})
	end
	function command.patch_with_raw()
		--: returns(OfGitDiffFiles)
		return made({ "--patch-with-raw" }, {})
	end
	function command.indent_heuristic()
		--: returns(OfGitDiffFiles)
		return made({ "--indent-heuristic" }, {})
	end
	function command.no_indent_heuristic()
		--: returns(OfGitDiffFiles)
		return made({ "--no-indent-heuristic" }, {})
	end
	function command.minimal()
		--: returns(OfGitDiffFiles)
		return made({ "--minimal" }, {})
	end
	function command.patience()
		--: returns(OfGitDiffFiles)
		return made({ "--patience" }, {})
	end
	function command.histogram()
		--: returns(OfGitDiffFiles)
		return made({ "--histogram" }, {})
	end
	function command.anchored(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "--anchored=" .. words.checked_text(value) }, {  })
	end
	function command.diff_algorithm(value)
		--: is(value, OneOf("patience", "minimal", "histogram", "myers"))
		--: returns(OfGitDiffFiles)
		return made({ "--diff-algorithm=" .. value }, {  })
	end
	function command.stat(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffFiles)
		if value then return made({ "--stat=" .. words.checked_text(value) }, {  }) end return made({ "--stat" }, {})
	end
	function command.compact_summary()
		--: returns(OfGitDiffFiles)
		return made({ "--compact-summary" }, {})
	end
	function command.numstat()
		--: returns(OfGitDiffFiles)
		return made({ "--numstat" }, {})
	end
	function command.shortstat()
		--: returns(OfGitDiffFiles)
		return made({ "--shortstat" }, {})
	end
	function command.dirstat(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffFiles)
		if value then return made({ "--dirstat=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat" }, {})
	end
	function command.cumulative()
		--: returns(OfGitDiffFiles)
		return made({ "--cumulative" }, {})
	end
	function command.dirstat_by_file(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffFiles)
		if value then return made({ "--dirstat-by-file=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat-by-file" }, {})
	end
	function command.summary()
		--: returns(OfGitDiffFiles)
		return made({ "--summary" }, {})
	end
	function command.patch_with_stat()
		--: returns(OfGitDiffFiles)
		return made({ "--patch-with-stat" }, {})
	end
	function command.z()
		--: returns(OfGitDiffFiles)
		return made({ "-z" }, {})
	end
	function command.name_only()
		--: returns(OfGitDiffFiles)
		return made({ "--name-only" }, {})
	end
	function command.name_status()
		--: returns(OfGitDiffFiles)
		return made({ "--name-status" }, {})
	end
	function command.submodule(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffFiles)
		if value then return made({ "--submodule=" .. words.checked_text(value) }, {  }) end return made({ "--submodule" }, {})
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffFiles)
		if value then return made({ "--color=" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.no_color()
		--: returns(OfGitDiffFiles)
		return made({ "--no-color" }, {})
	end
	function command.color_moved(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffFiles)
		if value then return made({ "--color-moved=" .. words.checked_text(value) }, {  }) end return made({ "--color-moved" }, {})
	end
	function command.no_color_moved()
		--: returns(OfGitDiffFiles)
		return made({ "--no-color-moved" }, {})
	end
	function command.color_moved_ws(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "--color-moved-ws=" .. words.checked_text(value) }, {  })
	end
	function command.no_color_moved_ws()
		--: returns(OfGitDiffFiles)
		return made({ "--no-color-moved-ws" }, {})
	end
	function command.word_diff(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffFiles)
		if value then return made({ "--word-diff=" .. words.checked_text(value) }, {  }) end return made({ "--word-diff" }, {})
	end
	function command.word_diff_regex(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "--word-diff-regex=" .. words.checked_text(value) }, {  })
	end
	function command.color_words(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffFiles)
		if value then return made({ "--color-words=" .. words.checked_text(value) }, {  }) end return made({ "--color-words" }, {})
	end
	function command.no_renames()
		--: returns(OfGitDiffFiles)
		return made({ "--no-renames" }, {})
	end
	function command.rename_empty()
		--: returns(OfGitDiffFiles)
		return made({ "--rename-empty" }, {})
	end
	function command.no_rename_empty()
		--: returns(OfGitDiffFiles)
		return made({ "--no-rename-empty" }, {})
	end
	function command.check()
		--: returns(OfGitDiffFiles)
		return made({ "--check" }, {})
	end
	function command.ws_error_highlight(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "--ws-error-highlight=" .. words.checked_text(value) }, {  })
	end
	function command.full_index()
		--: returns(OfGitDiffFiles)
		return made({ "--full-index" }, {})
	end
	function command.binary()
		--: returns(OfGitDiffFiles)
		return made({ "--binary" }, {})
	end
	function command.abbrev(value)
		--: is(value, Optional(Number))
		--: returns(OfGitDiffFiles)
		if value then return made({ "--abbrev=" .. words.text_from_number(value) }, {  }) end return made({ "--abbrev" }, {})
	end
	function command.break_rewrites(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffFiles)
		if value then return made({ "--break-rewrites=" .. words.checked_text(value) }, {  }) end return made({ "--break-rewrites" }, {})
	end
	function command.find_renames(value)
		--: is(value, Optional(Number))
		--: returns(OfGitDiffFiles)
		if value then return made({ "--find-renames=" .. words.text_from_number(value) }, {  }) end return made({ "--find-renames" }, {})
	end
	function command.find_copies(value)
		--: is(value, Optional(Number))
		--: returns(OfGitDiffFiles)
		if value then return made({ "--find-copies=" .. words.text_from_number(value) }, {  }) end return made({ "--find-copies" }, {})
	end
	function command.find_copies_harder()
		--: returns(OfGitDiffFiles)
		return made({ "--find-copies-harder" }, {})
	end
	function command.irreversible_delete()
		--: returns(OfGitDiffFiles)
		return made({ "--irreversible-delete" }, {})
	end
	function command.l(value)
		--: is(value, Number)
		--: returns(OfGitDiffFiles)
		return made({ "-l" .. words.text_from_number(value) }, {  })
	end
	function command.diff_filter(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffFiles)
		if value then return made({ "--diff-filter=" .. words.checked_text(value) }, {  }) end return made({ "--diff-filter" }, {})
	end
	function command.S(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "-S" .. words.checked_text(value) }, {  })
	end
	function command.G(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "-G" .. words.checked_text(value) }, {  })
	end
	function command.find_object(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "--find-object=" .. words.checked_text(value) }, {  })
	end
	function command.pickaxe_all()
		--: returns(OfGitDiffFiles)
		return made({ "--pickaxe-all" }, {})
	end
	function command.pickaxe_regex()
		--: returns(OfGitDiffFiles)
		return made({ "--pickaxe-regex" }, {})
	end
	function command.O(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "-O" .. words.checked_text(value) }, {  })
	end
	function command.skip_to(value)
		--: is(value, Place)
		--: returns(OfGitDiffFiles)
		return made({ "--skip-to=" .. value.path }, { value })
	end
	function command.rotate_to(value)
		--: is(value, Place)
		--: returns(OfGitDiffFiles)
		return made({ "--rotate-to=" .. value.path }, { value })
	end
	function command.R()
		--: returns(OfGitDiffFiles)
		return made({ "-R" }, {})
	end
	function command.relative(value)
		--: is(value, Optional(Place))
		--: returns(OfGitDiffFiles)
		if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {})
	end
	function command.no_relative()
		--: returns(OfGitDiffFiles)
		return made({ "--no-relative" }, {})
	end
	function command.text_()
		--: returns(OfGitDiffFiles)
		return made({ "--text" }, {})
	end
	function command.ignore_cr_at_eol()
		--: returns(OfGitDiffFiles)
		return made({ "--ignore-cr-at-eol" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfGitDiffFiles)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfGitDiffFiles)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfGitDiffFiles)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfGitDiffFiles)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_matching_lines(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "--ignore-matching-lines=" .. words.checked_text(value) }, {  })
	end
	function command.inter_hunk_context(value)
		--: is(value, Number)
		--: returns(OfGitDiffFiles)
		return made({ "--inter-hunk-context=" .. words.text_from_number(value) }, {  })
	end
	function command.function_context()
		--: returns(OfGitDiffFiles)
		return made({ "--function-context" }, {})
	end
	function command.exit_code()
		--: returns(OfGitDiffFiles)
		return made({ "--exit-code" }, {})
	end
	function command.quiet()
		--: returns(OfGitDiffFiles)
		return made({ "--quiet" }, {})
	end
	function command.ext_diff()
		--: returns(OfGitDiffFiles)
		return made({ "--ext-diff" }, {})
	end
	function command.no_ext_diff()
		--: returns(OfGitDiffFiles)
		return made({ "--no-ext-diff" }, {})
	end
	function command.textconv()
		--: returns(OfGitDiffFiles)
		return made({ "--textconv" }, {})
	end
	function command.no_textconv()
		--: returns(OfGitDiffFiles)
		return made({ "--no-textconv" }, {})
	end
	function command.ignore_submodules(value)
		--: is(value, Optional(OneOf("none", "untracked", "dirty", "all")))
		--: returns(OfGitDiffFiles)
		if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {})
	end
	function command.src_prefix(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "--src-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.dst_prefix(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "--dst-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.no_prefix()
		--: returns(OfGitDiffFiles)
		return made({ "--no-prefix" }, {})
	end
	function command.default_prefix()
		--: returns(OfGitDiffFiles)
		return made({ "--default-prefix" }, {})
	end
	function command.line_prefix(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "--line-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.ita_invisible_in_index()
		--: returns(OfGitDiffFiles)
		return made({ "--ita-invisible-in-index" }, {})
	end
	function command.max_depth(value)
		--: is(value, String)
		--: returns(OfGitDiffFiles)
		return made({ "--max-depth=" .. words.checked_text(value) }, {  })
	end
	function command.base()
		--: returns(OfGitDiffFiles)
		return made({ "--base" }, {})
	end
	function command.ours()
		--: returns(OfGitDiffFiles)
		return made({ "--ours" }, {})
	end
	function command.theirs()
		--: returns(OfGitDiffFiles)
		return made({ "--theirs" }, {})
	end
	function command.cc_()
		--: returns(OfGitDiffFiles)
		return made({ "--cc" }, {})
	end
	function command.q()
		--: returns(OfGitDiffFiles)
		return made({ "-q" }, {})
	end
	M.diff_files = command
end

--: OfGitDiffIndex = { is = "git diff-index", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitDiffIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitDiffIndex)
		return { is = "git diff-index", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitDiffIndex))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "diff-index" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitDiffIndex)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ words.checked_text(value) }, {})
	end
	function command.patch()
		--: returns(OfGitDiffIndex)
		return made({ "--patch" }, {})
	end
	function command.no_patch()
		--: returns(OfGitDiffIndex)
		return made({ "--no-patch" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfGitDiffIndex)
		return made({ "--unified=" .. words.text_from_number(value) }, {  })
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfGitDiffIndex)
		return made({ "--output=" .. value.path }, { value })
	end
	function command.output_indicator_new(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "--output-indicator-new=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_old(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "--output-indicator-old=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_context(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "--output-indicator-context=" .. words.checked_text(value) }, {  })
	end
	function command.raw_()
		--: returns(OfGitDiffIndex)
		return made({ "--raw" }, {})
	end
	function command.patch_with_raw()
		--: returns(OfGitDiffIndex)
		return made({ "--patch-with-raw" }, {})
	end
	function command.indent_heuristic()
		--: returns(OfGitDiffIndex)
		return made({ "--indent-heuristic" }, {})
	end
	function command.no_indent_heuristic()
		--: returns(OfGitDiffIndex)
		return made({ "--no-indent-heuristic" }, {})
	end
	function command.minimal()
		--: returns(OfGitDiffIndex)
		return made({ "--minimal" }, {})
	end
	function command.patience()
		--: returns(OfGitDiffIndex)
		return made({ "--patience" }, {})
	end
	function command.histogram()
		--: returns(OfGitDiffIndex)
		return made({ "--histogram" }, {})
	end
	function command.anchored(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "--anchored=" .. words.checked_text(value) }, {  })
	end
	function command.diff_algorithm(value)
		--: is(value, OneOf("patience", "minimal", "histogram", "myers"))
		--: returns(OfGitDiffIndex)
		return made({ "--diff-algorithm=" .. value }, {  })
	end
	function command.stat(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffIndex)
		if value then return made({ "--stat=" .. words.checked_text(value) }, {  }) end return made({ "--stat" }, {})
	end
	function command.compact_summary()
		--: returns(OfGitDiffIndex)
		return made({ "--compact-summary" }, {})
	end
	function command.numstat()
		--: returns(OfGitDiffIndex)
		return made({ "--numstat" }, {})
	end
	function command.shortstat()
		--: returns(OfGitDiffIndex)
		return made({ "--shortstat" }, {})
	end
	function command.dirstat(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffIndex)
		if value then return made({ "--dirstat=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat" }, {})
	end
	function command.cumulative()
		--: returns(OfGitDiffIndex)
		return made({ "--cumulative" }, {})
	end
	function command.dirstat_by_file(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffIndex)
		if value then return made({ "--dirstat-by-file=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat-by-file" }, {})
	end
	function command.summary()
		--: returns(OfGitDiffIndex)
		return made({ "--summary" }, {})
	end
	function command.patch_with_stat()
		--: returns(OfGitDiffIndex)
		return made({ "--patch-with-stat" }, {})
	end
	function command.z()
		--: returns(OfGitDiffIndex)
		return made({ "-z" }, {})
	end
	function command.name_only()
		--: returns(OfGitDiffIndex)
		return made({ "--name-only" }, {})
	end
	function command.name_status()
		--: returns(OfGitDiffIndex)
		return made({ "--name-status" }, {})
	end
	function command.submodule(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffIndex)
		if value then return made({ "--submodule=" .. words.checked_text(value) }, {  }) end return made({ "--submodule" }, {})
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffIndex)
		if value then return made({ "--color=" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.no_color()
		--: returns(OfGitDiffIndex)
		return made({ "--no-color" }, {})
	end
	function command.color_moved(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffIndex)
		if value then return made({ "--color-moved=" .. words.checked_text(value) }, {  }) end return made({ "--color-moved" }, {})
	end
	function command.no_color_moved()
		--: returns(OfGitDiffIndex)
		return made({ "--no-color-moved" }, {})
	end
	function command.color_moved_ws(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "--color-moved-ws=" .. words.checked_text(value) }, {  })
	end
	function command.no_color_moved_ws()
		--: returns(OfGitDiffIndex)
		return made({ "--no-color-moved-ws" }, {})
	end
	function command.word_diff(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffIndex)
		if value then return made({ "--word-diff=" .. words.checked_text(value) }, {  }) end return made({ "--word-diff" }, {})
	end
	function command.word_diff_regex(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "--word-diff-regex=" .. words.checked_text(value) }, {  })
	end
	function command.color_words(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffIndex)
		if value then return made({ "--color-words=" .. words.checked_text(value) }, {  }) end return made({ "--color-words" }, {})
	end
	function command.no_renames()
		--: returns(OfGitDiffIndex)
		return made({ "--no-renames" }, {})
	end
	function command.rename_empty()
		--: returns(OfGitDiffIndex)
		return made({ "--rename-empty" }, {})
	end
	function command.no_rename_empty()
		--: returns(OfGitDiffIndex)
		return made({ "--no-rename-empty" }, {})
	end
	function command.check()
		--: returns(OfGitDiffIndex)
		return made({ "--check" }, {})
	end
	function command.ws_error_highlight(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "--ws-error-highlight=" .. words.checked_text(value) }, {  })
	end
	function command.full_index()
		--: returns(OfGitDiffIndex)
		return made({ "--full-index" }, {})
	end
	function command.binary()
		--: returns(OfGitDiffIndex)
		return made({ "--binary" }, {})
	end
	function command.abbrev(value)
		--: is(value, Optional(Number))
		--: returns(OfGitDiffIndex)
		if value then return made({ "--abbrev=" .. words.text_from_number(value) }, {  }) end return made({ "--abbrev" }, {})
	end
	function command.break_rewrites(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffIndex)
		if value then return made({ "--break-rewrites=" .. words.checked_text(value) }, {  }) end return made({ "--break-rewrites" }, {})
	end
	function command.find_renames(value)
		--: is(value, Optional(Number))
		--: returns(OfGitDiffIndex)
		if value then return made({ "--find-renames=" .. words.text_from_number(value) }, {  }) end return made({ "--find-renames" }, {})
	end
	function command.find_copies(value)
		--: is(value, Optional(Number))
		--: returns(OfGitDiffIndex)
		if value then return made({ "--find-copies=" .. words.text_from_number(value) }, {  }) end return made({ "--find-copies" }, {})
	end
	function command.find_copies_harder()
		--: returns(OfGitDiffIndex)
		return made({ "--find-copies-harder" }, {})
	end
	function command.irreversible_delete()
		--: returns(OfGitDiffIndex)
		return made({ "--irreversible-delete" }, {})
	end
	function command.l(value)
		--: is(value, Number)
		--: returns(OfGitDiffIndex)
		return made({ "-l" .. words.text_from_number(value) }, {  })
	end
	function command.diff_filter(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffIndex)
		if value then return made({ "--diff-filter=" .. words.checked_text(value) }, {  }) end return made({ "--diff-filter" }, {})
	end
	function command.S(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "-S" .. words.checked_text(value) }, {  })
	end
	function command.G(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "-G" .. words.checked_text(value) }, {  })
	end
	function command.find_object(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "--find-object=" .. words.checked_text(value) }, {  })
	end
	function command.pickaxe_all()
		--: returns(OfGitDiffIndex)
		return made({ "--pickaxe-all" }, {})
	end
	function command.pickaxe_regex()
		--: returns(OfGitDiffIndex)
		return made({ "--pickaxe-regex" }, {})
	end
	function command.O(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "-O" .. words.checked_text(value) }, {  })
	end
	function command.skip_to(value)
		--: is(value, Place)
		--: returns(OfGitDiffIndex)
		return made({ "--skip-to=" .. value.path }, { value })
	end
	function command.rotate_to(value)
		--: is(value, Place)
		--: returns(OfGitDiffIndex)
		return made({ "--rotate-to=" .. value.path }, { value })
	end
	function command.R()
		--: returns(OfGitDiffIndex)
		return made({ "-R" }, {})
	end
	function command.relative(value)
		--: is(value, Optional(Place))
		--: returns(OfGitDiffIndex)
		if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {})
	end
	function command.no_relative()
		--: returns(OfGitDiffIndex)
		return made({ "--no-relative" }, {})
	end
	function command.text_()
		--: returns(OfGitDiffIndex)
		return made({ "--text" }, {})
	end
	function command.ignore_cr_at_eol()
		--: returns(OfGitDiffIndex)
		return made({ "--ignore-cr-at-eol" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfGitDiffIndex)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfGitDiffIndex)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfGitDiffIndex)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfGitDiffIndex)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_matching_lines(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "--ignore-matching-lines=" .. words.checked_text(value) }, {  })
	end
	function command.inter_hunk_context(value)
		--: is(value, Number)
		--: returns(OfGitDiffIndex)
		return made({ "--inter-hunk-context=" .. words.text_from_number(value) }, {  })
	end
	function command.function_context()
		--: returns(OfGitDiffIndex)
		return made({ "--function-context" }, {})
	end
	function command.exit_code()
		--: returns(OfGitDiffIndex)
		return made({ "--exit-code" }, {})
	end
	function command.quiet()
		--: returns(OfGitDiffIndex)
		return made({ "--quiet" }, {})
	end
	function command.ext_diff()
		--: returns(OfGitDiffIndex)
		return made({ "--ext-diff" }, {})
	end
	function command.no_ext_diff()
		--: returns(OfGitDiffIndex)
		return made({ "--no-ext-diff" }, {})
	end
	function command.textconv()
		--: returns(OfGitDiffIndex)
		return made({ "--textconv" }, {})
	end
	function command.no_textconv()
		--: returns(OfGitDiffIndex)
		return made({ "--no-textconv" }, {})
	end
	function command.ignore_submodules(value)
		--: is(value, Optional(OneOf("none", "untracked", "dirty", "all")))
		--: returns(OfGitDiffIndex)
		if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {})
	end
	function command.src_prefix(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "--src-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.dst_prefix(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "--dst-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.no_prefix()
		--: returns(OfGitDiffIndex)
		return made({ "--no-prefix" }, {})
	end
	function command.default_prefix()
		--: returns(OfGitDiffIndex)
		return made({ "--default-prefix" }, {})
	end
	function command.line_prefix(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "--line-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.ita_invisible_in_index()
		--: returns(OfGitDiffIndex)
		return made({ "--ita-invisible-in-index" }, {})
	end
	function command.max_depth(value)
		--: is(value, String)
		--: returns(OfGitDiffIndex)
		return made({ "--max-depth=" .. words.checked_text(value) }, {  })
	end
	function command.cached()
		--: returns(OfGitDiffIndex)
		return made({ "--cached" }, {})
	end
	function command.merge_base()
		--: returns(OfGitDiffIndex)
		return made({ "--merge-base" }, {})
	end
	function command.m()
		--: returns(OfGitDiffIndex)
		return made({ "-m" }, {})
	end
	M.diff_index = command
end

--: OfGitDiffPairs = { is = "git diff-pairs", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitDiffPairs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitDiffPairs)
		return { is = "git diff-pairs", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitDiffPairs))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "diff-pairs" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitDiffPairs)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ words.checked_text(value) }, {})
	end
	function command.patch()
		--: returns(OfGitDiffPairs)
		return made({ "--patch" }, {})
	end
	function command.no_patch()
		--: returns(OfGitDiffPairs)
		return made({ "--no-patch" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfGitDiffPairs)
		return made({ "--unified=" .. words.text_from_number(value) }, {  })
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfGitDiffPairs)
		return made({ "--output=" .. value.path }, { value })
	end
	function command.output_indicator_new(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "--output-indicator-new=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_old(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "--output-indicator-old=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_context(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "--output-indicator-context=" .. words.checked_text(value) }, {  })
	end
	function command.raw_()
		--: returns(OfGitDiffPairs)
		return made({ "--raw" }, {})
	end
	function command.patch_with_raw()
		--: returns(OfGitDiffPairs)
		return made({ "--patch-with-raw" }, {})
	end
	function command.indent_heuristic()
		--: returns(OfGitDiffPairs)
		return made({ "--indent-heuristic" }, {})
	end
	function command.no_indent_heuristic()
		--: returns(OfGitDiffPairs)
		return made({ "--no-indent-heuristic" }, {})
	end
	function command.minimal()
		--: returns(OfGitDiffPairs)
		return made({ "--minimal" }, {})
	end
	function command.patience()
		--: returns(OfGitDiffPairs)
		return made({ "--patience" }, {})
	end
	function command.histogram()
		--: returns(OfGitDiffPairs)
		return made({ "--histogram" }, {})
	end
	function command.anchored(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "--anchored=" .. words.checked_text(value) }, {  })
	end
	function command.diff_algorithm(value)
		--: is(value, OneOf("patience", "minimal", "histogram", "myers"))
		--: returns(OfGitDiffPairs)
		return made({ "--diff-algorithm=" .. value }, {  })
	end
	function command.stat(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffPairs)
		if value then return made({ "--stat=" .. words.checked_text(value) }, {  }) end return made({ "--stat" }, {})
	end
	function command.compact_summary()
		--: returns(OfGitDiffPairs)
		return made({ "--compact-summary" }, {})
	end
	function command.numstat()
		--: returns(OfGitDiffPairs)
		return made({ "--numstat" }, {})
	end
	function command.shortstat()
		--: returns(OfGitDiffPairs)
		return made({ "--shortstat" }, {})
	end
	function command.dirstat(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffPairs)
		if value then return made({ "--dirstat=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat" }, {})
	end
	function command.cumulative()
		--: returns(OfGitDiffPairs)
		return made({ "--cumulative" }, {})
	end
	function command.dirstat_by_file(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffPairs)
		if value then return made({ "--dirstat-by-file=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat-by-file" }, {})
	end
	function command.summary()
		--: returns(OfGitDiffPairs)
		return made({ "--summary" }, {})
	end
	function command.patch_with_stat()
		--: returns(OfGitDiffPairs)
		return made({ "--patch-with-stat" }, {})
	end
	function command.z()
		--: returns(OfGitDiffPairs)
		return made({ "-z" }, {})
	end
	function command.name_only()
		--: returns(OfGitDiffPairs)
		return made({ "--name-only" }, {})
	end
	function command.name_status()
		--: returns(OfGitDiffPairs)
		return made({ "--name-status" }, {})
	end
	function command.submodule(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffPairs)
		if value then return made({ "--submodule=" .. words.checked_text(value) }, {  }) end return made({ "--submodule" }, {})
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffPairs)
		if value then return made({ "--color=" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.no_color()
		--: returns(OfGitDiffPairs)
		return made({ "--no-color" }, {})
	end
	function command.color_moved(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffPairs)
		if value then return made({ "--color-moved=" .. words.checked_text(value) }, {  }) end return made({ "--color-moved" }, {})
	end
	function command.no_color_moved()
		--: returns(OfGitDiffPairs)
		return made({ "--no-color-moved" }, {})
	end
	function command.color_moved_ws(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "--color-moved-ws=" .. words.checked_text(value) }, {  })
	end
	function command.no_color_moved_ws()
		--: returns(OfGitDiffPairs)
		return made({ "--no-color-moved-ws" }, {})
	end
	function command.word_diff(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffPairs)
		if value then return made({ "--word-diff=" .. words.checked_text(value) }, {  }) end return made({ "--word-diff" }, {})
	end
	function command.word_diff_regex(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "--word-diff-regex=" .. words.checked_text(value) }, {  })
	end
	function command.color_words(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffPairs)
		if value then return made({ "--color-words=" .. words.checked_text(value) }, {  }) end return made({ "--color-words" }, {})
	end
	function command.no_renames()
		--: returns(OfGitDiffPairs)
		return made({ "--no-renames" }, {})
	end
	function command.rename_empty()
		--: returns(OfGitDiffPairs)
		return made({ "--rename-empty" }, {})
	end
	function command.no_rename_empty()
		--: returns(OfGitDiffPairs)
		return made({ "--no-rename-empty" }, {})
	end
	function command.check()
		--: returns(OfGitDiffPairs)
		return made({ "--check" }, {})
	end
	function command.ws_error_highlight(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "--ws-error-highlight=" .. words.checked_text(value) }, {  })
	end
	function command.full_index()
		--: returns(OfGitDiffPairs)
		return made({ "--full-index" }, {})
	end
	function command.binary()
		--: returns(OfGitDiffPairs)
		return made({ "--binary" }, {})
	end
	function command.abbrev(value)
		--: is(value, Optional(Number))
		--: returns(OfGitDiffPairs)
		if value then return made({ "--abbrev=" .. words.text_from_number(value) }, {  }) end return made({ "--abbrev" }, {})
	end
	function command.break_rewrites(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffPairs)
		if value then return made({ "--break-rewrites=" .. words.checked_text(value) }, {  }) end return made({ "--break-rewrites" }, {})
	end
	function command.find_renames(value)
		--: is(value, Optional(Number))
		--: returns(OfGitDiffPairs)
		if value then return made({ "--find-renames=" .. words.text_from_number(value) }, {  }) end return made({ "--find-renames" }, {})
	end
	function command.find_copies(value)
		--: is(value, Optional(Number))
		--: returns(OfGitDiffPairs)
		if value then return made({ "--find-copies=" .. words.text_from_number(value) }, {  }) end return made({ "--find-copies" }, {})
	end
	function command.find_copies_harder()
		--: returns(OfGitDiffPairs)
		return made({ "--find-copies-harder" }, {})
	end
	function command.irreversible_delete()
		--: returns(OfGitDiffPairs)
		return made({ "--irreversible-delete" }, {})
	end
	function command.l(value)
		--: is(value, Number)
		--: returns(OfGitDiffPairs)
		return made({ "-l" .. words.text_from_number(value) }, {  })
	end
	function command.diff_filter(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffPairs)
		if value then return made({ "--diff-filter=" .. words.checked_text(value) }, {  }) end return made({ "--diff-filter" }, {})
	end
	function command.S(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "-S" .. words.checked_text(value) }, {  })
	end
	function command.G(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "-G" .. words.checked_text(value) }, {  })
	end
	function command.find_object(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "--find-object=" .. words.checked_text(value) }, {  })
	end
	function command.pickaxe_all()
		--: returns(OfGitDiffPairs)
		return made({ "--pickaxe-all" }, {})
	end
	function command.pickaxe_regex()
		--: returns(OfGitDiffPairs)
		return made({ "--pickaxe-regex" }, {})
	end
	function command.O(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "-O" .. words.checked_text(value) }, {  })
	end
	function command.skip_to(value)
		--: is(value, Place)
		--: returns(OfGitDiffPairs)
		return made({ "--skip-to=" .. value.path }, { value })
	end
	function command.rotate_to(value)
		--: is(value, Place)
		--: returns(OfGitDiffPairs)
		return made({ "--rotate-to=" .. value.path }, { value })
	end
	function command.R()
		--: returns(OfGitDiffPairs)
		return made({ "-R" }, {})
	end
	function command.relative(value)
		--: is(value, Optional(Place))
		--: returns(OfGitDiffPairs)
		if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {})
	end
	function command.no_relative()
		--: returns(OfGitDiffPairs)
		return made({ "--no-relative" }, {})
	end
	function command.text_()
		--: returns(OfGitDiffPairs)
		return made({ "--text" }, {})
	end
	function command.ignore_cr_at_eol()
		--: returns(OfGitDiffPairs)
		return made({ "--ignore-cr-at-eol" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfGitDiffPairs)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfGitDiffPairs)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfGitDiffPairs)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfGitDiffPairs)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_matching_lines(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "--ignore-matching-lines=" .. words.checked_text(value) }, {  })
	end
	function command.inter_hunk_context(value)
		--: is(value, Number)
		--: returns(OfGitDiffPairs)
		return made({ "--inter-hunk-context=" .. words.text_from_number(value) }, {  })
	end
	function command.function_context()
		--: returns(OfGitDiffPairs)
		return made({ "--function-context" }, {})
	end
	function command.exit_code()
		--: returns(OfGitDiffPairs)
		return made({ "--exit-code" }, {})
	end
	function command.quiet()
		--: returns(OfGitDiffPairs)
		return made({ "--quiet" }, {})
	end
	function command.ext_diff()
		--: returns(OfGitDiffPairs)
		return made({ "--ext-diff" }, {})
	end
	function command.no_ext_diff()
		--: returns(OfGitDiffPairs)
		return made({ "--no-ext-diff" }, {})
	end
	function command.textconv()
		--: returns(OfGitDiffPairs)
		return made({ "--textconv" }, {})
	end
	function command.no_textconv()
		--: returns(OfGitDiffPairs)
		return made({ "--no-textconv" }, {})
	end
	function command.ignore_submodules(value)
		--: is(value, Optional(OneOf("none", "untracked", "dirty", "all")))
		--: returns(OfGitDiffPairs)
		if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {})
	end
	function command.src_prefix(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "--src-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.dst_prefix(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "--dst-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.no_prefix()
		--: returns(OfGitDiffPairs)
		return made({ "--no-prefix" }, {})
	end
	function command.default_prefix()
		--: returns(OfGitDiffPairs)
		return made({ "--default-prefix" }, {})
	end
	function command.line_prefix(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "--line-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.ita_invisible_in_index()
		--: returns(OfGitDiffPairs)
		return made({ "--ita-invisible-in-index" }, {})
	end
	function command.max_depth(value)
		--: is(value, String)
		--: returns(OfGitDiffPairs)
		return made({ "--max-depth=" .. words.checked_text(value) }, {  })
	end
	M.diff_pairs = command
end

--: OfGitDiffTree = { is = "git diff-tree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitDiffTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitDiffTree)
		return { is = "git diff-tree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitDiffTree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "diff-tree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitDiffTree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ words.checked_text(value) }, {})
	end
	function command.patch()
		--: returns(OfGitDiffTree)
		return made({ "--patch" }, {})
	end
	function command.no_patch()
		--: returns(OfGitDiffTree)
		return made({ "--no-patch" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfGitDiffTree)
		return made({ "--unified=" .. words.text_from_number(value) }, {  })
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfGitDiffTree)
		return made({ "--output=" .. value.path }, { value })
	end
	function command.output_indicator_new(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "--output-indicator-new=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_old(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "--output-indicator-old=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_context(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "--output-indicator-context=" .. words.checked_text(value) }, {  })
	end
	function command.raw_()
		--: returns(OfGitDiffTree)
		return made({ "--raw" }, {})
	end
	function command.patch_with_raw()
		--: returns(OfGitDiffTree)
		return made({ "--patch-with-raw" }, {})
	end
	function command.indent_heuristic()
		--: returns(OfGitDiffTree)
		return made({ "--indent-heuristic" }, {})
	end
	function command.no_indent_heuristic()
		--: returns(OfGitDiffTree)
		return made({ "--no-indent-heuristic" }, {})
	end
	function command.minimal()
		--: returns(OfGitDiffTree)
		return made({ "--minimal" }, {})
	end
	function command.patience()
		--: returns(OfGitDiffTree)
		return made({ "--patience" }, {})
	end
	function command.histogram()
		--: returns(OfGitDiffTree)
		return made({ "--histogram" }, {})
	end
	function command.anchored(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "--anchored=" .. words.checked_text(value) }, {  })
	end
	function command.diff_algorithm(value)
		--: is(value, OneOf("patience", "minimal", "histogram", "myers"))
		--: returns(OfGitDiffTree)
		return made({ "--diff-algorithm=" .. value }, {  })
	end
	function command.stat(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffTree)
		if value then return made({ "--stat=" .. words.checked_text(value) }, {  }) end return made({ "--stat" }, {})
	end
	function command.compact_summary()
		--: returns(OfGitDiffTree)
		return made({ "--compact-summary" }, {})
	end
	function command.numstat()
		--: returns(OfGitDiffTree)
		return made({ "--numstat" }, {})
	end
	function command.shortstat()
		--: returns(OfGitDiffTree)
		return made({ "--shortstat" }, {})
	end
	function command.dirstat(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffTree)
		if value then return made({ "--dirstat=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat" }, {})
	end
	function command.cumulative()
		--: returns(OfGitDiffTree)
		return made({ "--cumulative" }, {})
	end
	function command.dirstat_by_file(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffTree)
		if value then return made({ "--dirstat-by-file=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat-by-file" }, {})
	end
	function command.summary()
		--: returns(OfGitDiffTree)
		return made({ "--summary" }, {})
	end
	function command.patch_with_stat()
		--: returns(OfGitDiffTree)
		return made({ "--patch-with-stat" }, {})
	end
	function command.z()
		--: returns(OfGitDiffTree)
		return made({ "-z" }, {})
	end
	function command.name_only()
		--: returns(OfGitDiffTree)
		return made({ "--name-only" }, {})
	end
	function command.name_status()
		--: returns(OfGitDiffTree)
		return made({ "--name-status" }, {})
	end
	function command.submodule(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffTree)
		if value then return made({ "--submodule=" .. words.checked_text(value) }, {  }) end return made({ "--submodule" }, {})
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffTree)
		if value then return made({ "--color=" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.no_color()
		--: returns(OfGitDiffTree)
		return made({ "--no-color" }, {})
	end
	function command.color_moved(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffTree)
		if value then return made({ "--color-moved=" .. words.checked_text(value) }, {  }) end return made({ "--color-moved" }, {})
	end
	function command.no_color_moved()
		--: returns(OfGitDiffTree)
		return made({ "--no-color-moved" }, {})
	end
	function command.color_moved_ws(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "--color-moved-ws=" .. words.checked_text(value) }, {  })
	end
	function command.no_color_moved_ws()
		--: returns(OfGitDiffTree)
		return made({ "--no-color-moved-ws" }, {})
	end
	function command.word_diff(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffTree)
		if value then return made({ "--word-diff=" .. words.checked_text(value) }, {  }) end return made({ "--word-diff" }, {})
	end
	function command.word_diff_regex(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "--word-diff-regex=" .. words.checked_text(value) }, {  })
	end
	function command.color_words(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffTree)
		if value then return made({ "--color-words=" .. words.checked_text(value) }, {  }) end return made({ "--color-words" }, {})
	end
	function command.no_renames()
		--: returns(OfGitDiffTree)
		return made({ "--no-renames" }, {})
	end
	function command.rename_empty()
		--: returns(OfGitDiffTree)
		return made({ "--rename-empty" }, {})
	end
	function command.no_rename_empty()
		--: returns(OfGitDiffTree)
		return made({ "--no-rename-empty" }, {})
	end
	function command.check()
		--: returns(OfGitDiffTree)
		return made({ "--check" }, {})
	end
	function command.ws_error_highlight(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "--ws-error-highlight=" .. words.checked_text(value) }, {  })
	end
	function command.full_index()
		--: returns(OfGitDiffTree)
		return made({ "--full-index" }, {})
	end
	function command.binary()
		--: returns(OfGitDiffTree)
		return made({ "--binary" }, {})
	end
	function command.abbrev(value)
		--: is(value, Optional(Number))
		--: returns(OfGitDiffTree)
		if value then return made({ "--abbrev=" .. words.text_from_number(value) }, {  }) end return made({ "--abbrev" }, {})
	end
	function command.break_rewrites(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffTree)
		if value then return made({ "--break-rewrites=" .. words.checked_text(value) }, {  }) end return made({ "--break-rewrites" }, {})
	end
	function command.find_renames(value)
		--: is(value, Optional(Number))
		--: returns(OfGitDiffTree)
		if value then return made({ "--find-renames=" .. words.text_from_number(value) }, {  }) end return made({ "--find-renames" }, {})
	end
	function command.find_copies(value)
		--: is(value, Optional(Number))
		--: returns(OfGitDiffTree)
		if value then return made({ "--find-copies=" .. words.text_from_number(value) }, {  }) end return made({ "--find-copies" }, {})
	end
	function command.find_copies_harder()
		--: returns(OfGitDiffTree)
		return made({ "--find-copies-harder" }, {})
	end
	function command.irreversible_delete()
		--: returns(OfGitDiffTree)
		return made({ "--irreversible-delete" }, {})
	end
	function command.l(value)
		--: is(value, Number)
		--: returns(OfGitDiffTree)
		return made({ "-l" .. words.text_from_number(value) }, {  })
	end
	function command.diff_filter(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffTree)
		if value then return made({ "--diff-filter=" .. words.checked_text(value) }, {  }) end return made({ "--diff-filter" }, {})
	end
	function command.S(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "-S" .. words.checked_text(value) }, {  })
	end
	function command.G(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "-G" .. words.checked_text(value) }, {  })
	end
	function command.find_object(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "--find-object=" .. words.checked_text(value) }, {  })
	end
	function command.pickaxe_all()
		--: returns(OfGitDiffTree)
		return made({ "--pickaxe-all" }, {})
	end
	function command.pickaxe_regex()
		--: returns(OfGitDiffTree)
		return made({ "--pickaxe-regex" }, {})
	end
	function command.O(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "-O" .. words.checked_text(value) }, {  })
	end
	function command.skip_to(value)
		--: is(value, Place)
		--: returns(OfGitDiffTree)
		return made({ "--skip-to=" .. value.path }, { value })
	end
	function command.rotate_to(value)
		--: is(value, Place)
		--: returns(OfGitDiffTree)
		return made({ "--rotate-to=" .. value.path }, { value })
	end
	function command.R()
		--: returns(OfGitDiffTree)
		return made({ "-R" }, {})
	end
	function command.relative(value)
		--: is(value, Optional(Place))
		--: returns(OfGitDiffTree)
		if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {})
	end
	function command.no_relative()
		--: returns(OfGitDiffTree)
		return made({ "--no-relative" }, {})
	end
	function command.text_()
		--: returns(OfGitDiffTree)
		return made({ "--text" }, {})
	end
	function command.ignore_cr_at_eol()
		--: returns(OfGitDiffTree)
		return made({ "--ignore-cr-at-eol" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfGitDiffTree)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfGitDiffTree)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfGitDiffTree)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfGitDiffTree)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_matching_lines(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "--ignore-matching-lines=" .. words.checked_text(value) }, {  })
	end
	function command.inter_hunk_context(value)
		--: is(value, Number)
		--: returns(OfGitDiffTree)
		return made({ "--inter-hunk-context=" .. words.text_from_number(value) }, {  })
	end
	function command.function_context()
		--: returns(OfGitDiffTree)
		return made({ "--function-context" }, {})
	end
	function command.exit_code()
		--: returns(OfGitDiffTree)
		return made({ "--exit-code" }, {})
	end
	function command.quiet()
		--: returns(OfGitDiffTree)
		return made({ "--quiet" }, {})
	end
	function command.ext_diff()
		--: returns(OfGitDiffTree)
		return made({ "--ext-diff" }, {})
	end
	function command.no_ext_diff()
		--: returns(OfGitDiffTree)
		return made({ "--no-ext-diff" }, {})
	end
	function command.textconv()
		--: returns(OfGitDiffTree)
		return made({ "--textconv" }, {})
	end
	function command.no_textconv()
		--: returns(OfGitDiffTree)
		return made({ "--no-textconv" }, {})
	end
	function command.ignore_submodules(value)
		--: is(value, Optional(OneOf("none", "untracked", "dirty", "all")))
		--: returns(OfGitDiffTree)
		if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {})
	end
	function command.src_prefix(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "--src-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.dst_prefix(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "--dst-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.no_prefix()
		--: returns(OfGitDiffTree)
		return made({ "--no-prefix" }, {})
	end
	function command.default_prefix()
		--: returns(OfGitDiffTree)
		return made({ "--default-prefix" }, {})
	end
	function command.line_prefix(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "--line-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.ita_invisible_in_index()
		--: returns(OfGitDiffTree)
		return made({ "--ita-invisible-in-index" }, {})
	end
	function command.max_depth(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "--max-depth=" .. words.checked_text(value) }, {  })
	end
	function command.r()
		--: returns(OfGitDiffTree)
		return made({ "-r" }, {})
	end
	function command.t()
		--: returns(OfGitDiffTree)
		return made({ "-t" }, {})
	end
	function command.root()
		--: returns(OfGitDiffTree)
		return made({ "--root" }, {})
	end
	function command.merge_base()
		--: returns(OfGitDiffTree)
		return made({ "--merge-base" }, {})
	end
	function command.stdin()
		--: returns(OfGitDiffTree)
		return made({ "--stdin" }, {})
	end
	function command.m()
		--: returns(OfGitDiffTree)
		return made({ "-m" }, {})
	end
	function command.v()
		--: returns(OfGitDiffTree)
		return made({ "-v" }, {})
	end
	function command.pretty(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffTree)
		if value then return made({ "--pretty=" .. words.checked_text(value) }, {  }) end return made({ "--pretty" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command.abbrev_commit()
		--: returns(OfGitDiffTree)
		return made({ "--abbrev-commit" }, {})
	end
	function command.no_abbrev_commit()
		--: returns(OfGitDiffTree)
		return made({ "--no-abbrev-commit" }, {})
	end
	function command.oneline()
		--: returns(OfGitDiffTree)
		return made({ "--oneline" }, {})
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfGitDiffTree)
		return made({ "--encoding=" .. words.checked_text(value) }, {  })
	end
	function command.expand_tabs(value)
		--: is(value, Number)
		--: returns(OfGitDiffTree)
		return made({ "--expand-tabs=" .. words.text_from_number(value) }, {  })
	end
	function command.expand_tabs_()
		--: returns(OfGitDiffTree)
		return made({ "--expand-tabs" }, {})
	end
	function command.no_expand_tabs()
		--: returns(OfGitDiffTree)
		return made({ "--no-expand-tabs" }, {})
	end
	function command.notes(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffTree)
		if value then return made({ "--notes=" .. words.checked_text(value) }, {  }) end return made({ "--notes" }, {})
	end
	function command.no_notes()
		--: returns(OfGitDiffTree)
		return made({ "--no-notes" }, {})
	end
	function command.show_notes_by_default()
		--: returns(OfGitDiffTree)
		return made({ "--show-notes-by-default" }, {})
	end
	function command.show_notes(value)
		--: is(value, Optional(String))
		--: returns(OfGitDiffTree)
		if value then return made({ "--show-notes=" .. words.checked_text(value) }, {  }) end return made({ "--show-notes" }, {})
	end
	function command.standard_notes()
		--: returns(OfGitDiffTree)
		return made({ "--standard-notes" }, {})
	end
	function command.no_standard_notes()
		--: returns(OfGitDiffTree)
		return made({ "--no-standard-notes" }, {})
	end
	function command.show_signature()
		--: returns(OfGitDiffTree)
		return made({ "--show-signature" }, {})
	end
	function command.no_commit_id()
		--: returns(OfGitDiffTree)
		return made({ "--no-commit-id" }, {})
	end
	function command.c()
		--: returns(OfGitDiffTree)
		return made({ "-c" }, {})
	end
	function command.cc()
		--: returns(OfGitDiffTree)
		return made({ "--cc" }, {})
	end
	function command.combined_all_paths()
		--: returns(OfGitDiffTree)
		return made({ "--combined-all-paths" }, {})
	end
	function command.always()
		--: returns(OfGitDiffTree)
		return made({ "--always" }, {})
	end
	M.diff_tree = command
end

--: OfGitDifftool = { is = "git difftool", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitDifftool, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitDifftool)
		return { is = "git difftool", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitDifftool))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "difftool" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitDifftool)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitDifftool)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitDifftool)
		return made({ words.checked_text(value) }, {})
	end
	function command.dir_diff()
		--: returns(OfGitDifftool)
		return made({ "--dir-diff" }, {})
	end
	function command.no_prompt()
		--: returns(OfGitDifftool)
		return made({ "--no-prompt" }, {})
	end
	function command.prompt()
		--: returns(OfGitDifftool)
		return made({ "--prompt" }, {})
	end
	function command.rotate_to(value)
		--: is(value, Place)
		--: returns(OfGitDifftool)
		return made({ "--rotate-to=" .. value.path }, { value })
	end
	function command.skip_to(value)
		--: is(value, Place)
		--: returns(OfGitDifftool)
		return made({ "--skip-to=" .. value.path }, { value })
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfGitDifftool)
		return made({ "--tool=" .. words.checked_text(value) }, {  })
	end
	function command.tool_help()
		--: returns(OfGitDifftool)
		return made({ "--tool-help" }, {})
	end
	function command.symlinks()
		--: returns(OfGitDifftool)
		return made({ "--symlinks" }, {})
	end
	function command.no_symlinks()
		--: returns(OfGitDifftool)
		return made({ "--no-symlinks" }, {})
	end
	function command.extcmd(value)
		--: is(value, String)
		--: returns(OfGitDifftool)
		return made({ "--extcmd=" .. words.checked_text(value) }, {  })
	end
	function command.gui()
		--: returns(OfGitDifftool)
		return made({ "--gui" }, {})
	end
	function command.no_gui()
		--: returns(OfGitDifftool)
		return made({ "--no-gui" }, {})
	end
	function command.trust_exit_code()
		--: returns(OfGitDifftool)
		return made({ "--trust-exit-code" }, {})
	end
	function command.no_trust_exit_code()
		--: returns(OfGitDifftool)
		return made({ "--no-trust-exit-code" }, {})
	end
	M.difftool = command
end

--: OfGitFastExport = { is = "git fast-export", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitFastExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitFastExport)
		return { is = "git fast-export", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitFastExport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "fast-export" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitFastExport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitFastExport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitFastExport)
		return made({ words.checked_text(value) }, {})
	end
	function command.progress(value)
		--: is(value, Number)
		--: returns(OfGitFastExport)
		return made({ "--progress=" .. words.text_from_number(value) }, {  })
	end
	function command.signed_tags(value)
		--: is(value, OneOf("verbatim", "warn-verbatim", "warn-strip", "strip", "abort"))
		--: returns(OfGitFastExport)
		return made({ "--signed-tags=" .. value }, {  })
	end
	function command.signed_commits(value)
		--: is(value, OneOf("verbatim", "warn-verbatim", "warn-strip", "strip", "abort"))
		--: returns(OfGitFastExport)
		return made({ "--signed-commits=" .. value }, {  })
	end
	function command.tag_of_filtered_object(value)
		--: is(value, OneOf("abort", "drop", "rewrite"))
		--: returns(OfGitFastExport)
		return made({ "--tag-of-filtered-object=" .. value }, {  })
	end
	function command.M()
		--: returns(OfGitFastExport)
		return made({ "-M" }, {})
	end
	function command.C()
		--: returns(OfGitFastExport)
		return made({ "-C" }, {})
	end
	function command.export_marks(value)
		--: is(value, Place)
		--: returns(OfGitFastExport)
		return made({ "--export-marks=" .. value.path }, { value })
	end
	function command.import_marks(value)
		--: is(value, Place)
		--: returns(OfGitFastExport)
		return made({ "--import-marks=" .. value.path }, { value })
	end
	function command.mark_tags()
		--: returns(OfGitFastExport)
		return made({ "--mark-tags" }, {})
	end
	function command.fake_missing_tagger()
		--: returns(OfGitFastExport)
		return made({ "--fake-missing-tagger" }, {})
	end
	function command.use_done_feature()
		--: returns(OfGitFastExport)
		return made({ "--use-done-feature" }, {})
	end
	function command.no_data()
		--: returns(OfGitFastExport)
		return made({ "--no-data" }, {})
	end
	function command.full_tree()
		--: returns(OfGitFastExport)
		return made({ "--full-tree" }, {})
	end
	function command.anonymize()
		--: returns(OfGitFastExport)
		return made({ "--anonymize" }, {})
	end
	function command.anonymize_map(value)
		--: is(value, String)
		--: returns(OfGitFastExport)
		return made({ "--anonymize-map=" .. words.checked_text(value) }, {  })
	end
	function command.reference_excluded_parents()
		--: returns(OfGitFastExport)
		return made({ "--reference-excluded-parents" }, {})
	end
	function command.show_original_ids()
		--: returns(OfGitFastExport)
		return made({ "--show-original-ids" }, {})
	end
	function command.reencode(value)
		--: is(value, OneOf("yes", "no", "abort"))
		--: returns(OfGitFastExport)
		return made({ "--reencode=" .. value }, {  })
	end
	function command.refspec()
		--: returns(OfGitFastExport)
		return made({ "--refspec" }, {})
	end
	M.fast_export = command
end

--: OfGitFastImport = { is = "git fast-import", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitFastImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitFastImport)
		return { is = "git fast-import", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitFastImport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "fast-import" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitFastImport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitFastImport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitFastImport)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfGitFastImport)
		return made({ "--force" }, {})
	end
	function command.quiet()
		--: returns(OfGitFastImport)
		return made({ "--quiet" }, {})
	end
	function command.stats()
		--: returns(OfGitFastImport)
		return made({ "--stats" }, {})
	end
	function command.allow_unsafe_features()
		--: returns(OfGitFastImport)
		return made({ "--allow-unsafe-features" }, {})
	end
	function command.signed_tags(value)
		--: is(value, String)
		--: returns(OfGitFastImport)
		return made({ "--signed-tags=" .. words.checked_text(value) }, {  })
	end
	function command.signed_commits(value)
		--: is(value, String)
		--: returns(OfGitFastImport)
		return made({ "--signed-commits=" .. words.checked_text(value) }, {  })
	end
	function command.cat_blob_fd(value)
		--: is(value, String)
		--: returns(OfGitFastImport)
		return made({ "--cat-blob-fd=" .. words.checked_text(value) }, {  })
	end
	function command.date_format(value)
		--: is(value, String)
		--: returns(OfGitFastImport)
		return made({ "--date-format=" .. words.checked_text(value) }, {  })
	end
	function command.done()
		--: returns(OfGitFastImport)
		return made({ "--done" }, {})
	end
	function command.export_marks(value)
		--: is(value, Place)
		--: returns(OfGitFastImport)
		return made({ "--export-marks=" .. value.path }, { value })
	end
	function command.import_marks(value)
		--: is(value, Place)
		--: returns(OfGitFastImport)
		return made({ "--import-marks=" .. value.path }, { value })
	end
	function command.import_marks_if_exists(value)
		--: is(value, Place)
		--: returns(OfGitFastImport)
		return made({ "--import-marks-if-exists=" .. value.path }, { value })
	end
	function command.relative_marks()
		--: returns(OfGitFastImport)
		return made({ "--relative-marks" }, {})
	end
	function command.no_relative_marks()
		--: returns(OfGitFastImport)
		return made({ "--no-relative-marks" }, {})
	end
	function command.rewrite_submodules_from(value)
		--: is(value, String)
		--: returns(OfGitFastImport)
		return made({ "--rewrite-submodules-from=" .. words.checked_text(value) }, {  })
	end
	function command.rewrite_submodules_to(value)
		--: is(value, String)
		--: returns(OfGitFastImport)
		return made({ "--rewrite-submodules-to=" .. words.checked_text(value) }, {  })
	end
	function command.active_branches(value)
		--: is(value, Number)
		--: returns(OfGitFastImport)
		return made({ "--active-branches=" .. words.text_from_number(value) }, {  })
	end
	function command.big_file_threshold(value)
		--: is(value, Number)
		--: returns(OfGitFastImport)
		return made({ "--big-file-threshold=" .. words.text_from_number(value) }, {  })
	end
	function command.depth(value)
		--: is(value, Number)
		--: returns(OfGitFastImport)
		return made({ "--depth=" .. words.text_from_number(value) }, {  })
	end
	function command.export_pack_edges(value)
		--: is(value, Place)
		--: returns(OfGitFastImport)
		return made({ "--export-pack-edges=" .. value.path }, { value })
	end
	function command.max_pack_size(value)
		--: is(value, Number)
		--: returns(OfGitFastImport)
		return made({ "--max-pack-size=" .. words.text_from_number(value) }, {  })
	end
	M.fast_import = command
end

--: OfGitFetch = { is = "git fetch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitFetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitFetch)
		return { is = "git fetch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitFetch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "fetch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitFetch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitFetch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitFetch)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfGitFetch)
		return made({ "--all" }, {})
	end
	function command.no_all()
		--: returns(OfGitFetch)
		return made({ "--no-all" }, {})
	end
	function command.append()
		--: returns(OfGitFetch)
		return made({ "--append" }, {})
	end
	function command.atomic()
		--: returns(OfGitFetch)
		return made({ "--atomic" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGitFetch)
		return made({ "--depth=" .. words.checked_text(value) }, {  })
	end
	function command.deepen(value)
		--: is(value, String)
		--: returns(OfGitFetch)
		return made({ "--deepen=" .. words.checked_text(value) }, {  })
	end
	function command.shallow_since(value)
		--: is(value, String)
		--: returns(OfGitFetch)
		return made({ "--shallow-since=" .. words.checked_text(value) }, {  })
	end
	function command.shallow_exclude(value)
		--: is(value, String)
		--: returns(OfGitFetch)
		return made({ "--shallow-exclude=" .. words.checked_text(value) }, {  })
	end
	function command.unshallow()
		--: returns(OfGitFetch)
		return made({ "--unshallow" }, {})
	end
	function command.update_shallow()
		--: returns(OfGitFetch)
		return made({ "--update-shallow" }, {})
	end
	function command.negotiation_restrict(value)
		--: is(value, String)
		--: returns(OfGitFetch)
		return made({ "--negotiation-restrict=" .. words.checked_text(value) }, {  })
	end
	function command.negotiation_tip(value)
		--: is(value, String)
		--: returns(OfGitFetch)
		return made({ "--negotiation-tip=" .. words.checked_text(value) }, {  })
	end
	function command.negotiation_include(value)
		--: is(value, String)
		--: returns(OfGitFetch)
		return made({ "--negotiation-include=" .. words.checked_text(value) }, {  })
	end
	function command.negotiate_only()
		--: returns(OfGitFetch)
		return made({ "--negotiate-only" }, {})
	end
	function command.dry_run()
		--: returns(OfGitFetch)
		return made({ "--dry-run" }, {})
	end
	function command.porcelain()
		--: returns(OfGitFetch)
		return made({ "--porcelain" }, {})
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfGitFetch)
		return made({ "--filter=" .. words.checked_text(value) }, {  })
	end
	function command.write_fetch_head()
		--: returns(OfGitFetch)
		return made({ "--write-fetch-head" }, {})
	end
	function command.no_write_fetch_head()
		--: returns(OfGitFetch)
		return made({ "--no-write-fetch-head" }, {})
	end
	function command.force()
		--: returns(OfGitFetch)
		return made({ "--force" }, {})
	end
	function command.keep()
		--: returns(OfGitFetch)
		return made({ "--keep" }, {})
	end
	function command.multiple()
		--: returns(OfGitFetch)
		return made({ "--multiple" }, {})
	end
	function command.auto_maintenance()
		--: returns(OfGitFetch)
		return made({ "--auto-maintenance" }, {})
	end
	function command.no_auto_maintenance()
		--: returns(OfGitFetch)
		return made({ "--no-auto-maintenance" }, {})
	end
	function command.auto_gc()
		--: returns(OfGitFetch)
		return made({ "--auto-gc" }, {})
	end
	function command.no_auto_gc()
		--: returns(OfGitFetch)
		return made({ "--no-auto-gc" }, {})
	end
	function command.write_commit_graph()
		--: returns(OfGitFetch)
		return made({ "--write-commit-graph" }, {})
	end
	function command.no_write_commit_graph()
		--: returns(OfGitFetch)
		return made({ "--no-write-commit-graph" }, {})
	end
	function command.prefetch()
		--: returns(OfGitFetch)
		return made({ "--prefetch" }, {})
	end
	function command.prune()
		--: returns(OfGitFetch)
		return made({ "--prune" }, {})
	end
	function command.prune_tags()
		--: returns(OfGitFetch)
		return made({ "--prune-tags" }, {})
	end
	function command.no_tags()
		--: returns(OfGitFetch)
		return made({ "--no-tags" }, {})
	end
	function command.refetch()
		--: returns(OfGitFetch)
		return made({ "--refetch" }, {})
	end
	function command.refmap(value)
		--: is(value, String)
		--: returns(OfGitFetch)
		return made({ "--refmap=" .. words.checked_text(value) }, {  })
	end
	function command.tags()
		--: returns(OfGitFetch)
		return made({ "--tags" }, {})
	end
	function command.recurse_submodules(value)
		--: is(value, Optional(OneOf("yes", "on-demand", "no")))
		--: returns(OfGitFetch)
		if value then return made({ "--recurse-submodules=" .. value }, {  }) end return made({ "--recurse-submodules" }, {})
	end
	function command.jobs(value)
		--: is(value, Number)
		--: returns(OfGitFetch)
		return made({ "--jobs=" .. words.text_from_number(value) }, {  })
	end
	function command.no_recurse_submodules()
		--: returns(OfGitFetch)
		return made({ "--no-recurse-submodules" }, {})
	end
	function command.set_upstream()
		--: returns(OfGitFetch)
		return made({ "--set-upstream" }, {})
	end
	function command.submodule_prefix(value)
		--: is(value, Place)
		--: returns(OfGitFetch)
		return made({ "--submodule-prefix=" .. value.path }, { value })
	end
	function command.recurse_submodules_default(value)
		--: is(value, OneOf("yes", "on-demand"))
		--: returns(OfGitFetch)
		return made({ "--recurse-submodules-default=" .. value }, {  })
	end
	function command.update_head_ok()
		--: returns(OfGitFetch)
		return made({ "--update-head-ok" }, {})
	end
	function command.upload_pack(value)
		--: is(value, String)
		--: returns(OfGitFetch)
		return made({ "--upload-pack", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfGitFetch)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfGitFetch)
		return made({ "--verbose" }, {})
	end
	function command.progress()
		--: returns(OfGitFetch)
		return made({ "--progress" }, {})
	end
	function command.server_option(value)
		--: is(value, String)
		--: returns(OfGitFetch)
		return made({ "--server-option=" .. words.checked_text(value) }, {  })
	end
	function command.show_forced_updates()
		--: returns(OfGitFetch)
		return made({ "--show-forced-updates" }, {})
	end
	function command.no_show_forced_updates()
		--: returns(OfGitFetch)
		return made({ "--no-show-forced-updates" }, {})
	end
	function command.ipv4()
		--: returns(OfGitFetch)
		return made({ "--ipv4" }, {})
	end
	function command.ipv6()
		--: returns(OfGitFetch)
		return made({ "--ipv6" }, {})
	end
	function command.stdin()
		--: returns(OfGitFetch)
		return made({ "--stdin" }, {})
	end
	M.fetch = command
end

--: OfGitFetchPack = { is = "git fetch-pack", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitFetchPack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitFetchPack)
		return { is = "git fetch-pack", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitFetchPack))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "fetch-pack" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitFetchPack)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitFetchPack)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitFetchPack)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfGitFetchPack)
		return made({ "--quiet" }, {})
	end
	function command.keep()
		--: returns(OfGitFetchPack)
		return made({ "--keep" }, {})
	end
	function command.all()
		--: returns(OfGitFetchPack)
		return made({ "--all" }, {})
	end
	function command.stdin()
		--: returns(OfGitFetchPack)
		return made({ "--stdin" }, {})
	end
	function command.quiet_()
		--: returns(OfGitFetchPack)
		return made({ "--quiet" }, {})
	end
	function command.keep_()
		--: returns(OfGitFetchPack)
		return made({ "--keep" }, {})
	end
	function command.thin()
		--: returns(OfGitFetchPack)
		return made({ "--thin" }, {})
	end
	function command.include_tag()
		--: returns(OfGitFetchPack)
		return made({ "--include-tag" }, {})
	end
	function command.upload_pack(value)
		--: is(value, String)
		--: returns(OfGitFetchPack)
		return made({ "--upload-pack=" .. words.checked_text(value) }, {  })
	end
	function command.exec(value)
		--: is(value, String)
		--: returns(OfGitFetchPack)
		return made({ "--exec=" .. words.checked_text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, Number)
		--: returns(OfGitFetchPack)
		return made({ "--depth=" .. words.text_from_number(value) }, {  })
	end
	function command.shallow_since(value)
		--: is(value, String)
		--: returns(OfGitFetchPack)
		return made({ "--shallow-since=" .. words.checked_text(value) }, {  })
	end
	function command.shallow_exclude(value)
		--: is(value, String)
		--: returns(OfGitFetchPack)
		return made({ "--shallow-exclude=" .. words.checked_text(value) }, {  })
	end
	function command.deepen_relative()
		--: returns(OfGitFetchPack)
		return made({ "--deepen-relative" }, {})
	end
	function command.refetch()
		--: returns(OfGitFetchPack)
		return made({ "--refetch" }, {})
	end
	function command.no_progress()
		--: returns(OfGitFetchPack)
		return made({ "--no-progress" }, {})
	end
	function command.check_self_contained_and_connected()
		--: returns(OfGitFetchPack)
		return made({ "--check-self-contained-and-connected" }, {})
	end
	function command.v()
		--: returns(OfGitFetchPack)
		return made({ "-v" }, {})
	end
	M.fetch_pack = command
end

--: OfGitFilterBranch = { is = "git filter-branch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitFilterBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitFilterBranch)
		return { is = "git filter-branch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitFilterBranch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "filter-branch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitFilterBranch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitFilterBranch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitFilterBranch)
		return made({ words.checked_text(value) }, {})
	end
	function command.setup(value)
		--: is(value, String)
		--: returns(OfGitFilterBranch)
		return made({ "--setup", words.checked_text(value) }, {  })
	end
	function command.subdirectory_filter(value)
		--: is(value, Place)
		--: returns(OfGitFilterBranch)
		return made({ "--subdirectory-filter", value.path }, { value })
	end
	function command.env_filter(value)
		--: is(value, String)
		--: returns(OfGitFilterBranch)
		return made({ "--env-filter", words.checked_text(value) }, {  })
	end
	function command.tree_filter(value)
		--: is(value, String)
		--: returns(OfGitFilterBranch)
		return made({ "--tree-filter", words.checked_text(value) }, {  })
	end
	function command.index_filter(value)
		--: is(value, String)
		--: returns(OfGitFilterBranch)
		return made({ "--index-filter", words.checked_text(value) }, {  })
	end
	function command.parent_filter(value)
		--: is(value, String)
		--: returns(OfGitFilterBranch)
		return made({ "--parent-filter", words.checked_text(value) }, {  })
	end
	function command.msg_filter(value)
		--: is(value, String)
		--: returns(OfGitFilterBranch)
		return made({ "--msg-filter", words.checked_text(value) }, {  })
	end
	function command.commit_filter(value)
		--: is(value, String)
		--: returns(OfGitFilterBranch)
		return made({ "--commit-filter", words.checked_text(value) }, {  })
	end
	function command.tag_name_filter(value)
		--: is(value, String)
		--: returns(OfGitFilterBranch)
		return made({ "--tag-name-filter", words.checked_text(value) }, {  })
	end
	function command.prune_empty()
		--: returns(OfGitFilterBranch)
		return made({ "--prune-empty" }, {})
	end
	function command.original(value)
		--: is(value, String)
		--: returns(OfGitFilterBranch)
		return made({ "--original", words.checked_text(value) }, {  })
	end
	function command.d(value)
		--: is(value, Place)
		--: returns(OfGitFilterBranch)
		return made({ "-d", value.path }, { value })
	end
	function command.force()
		--: returns(OfGitFilterBranch)
		return made({ "--force" }, {})
	end
	function command.state_branch(value)
		--: is(value, String)
		--: returns(OfGitFilterBranch)
		return made({ "--state-branch", words.checked_text(value) }, {  })
	end
	M.filter_branch = command
end

--: OfGitFmtMergeMsg = { is = "git fmt-merge-msg", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitFmtMergeMsg, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitFmtMergeMsg)
		return { is = "git fmt-merge-msg", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitFmtMergeMsg))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "fmt-merge-msg" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitFmtMergeMsg)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitFmtMergeMsg)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitFmtMergeMsg)
		return made({ words.checked_text(value) }, {})
	end
	function command.log(value)
		--: is(value, Optional(Number))
		--: returns(OfGitFmtMergeMsg)
		if value then return made({ "--log=" .. words.text_from_number(value) }, {  }) end return made({ "--log" }, {})
	end
	function command.no_log()
		--: returns(OfGitFmtMergeMsg)
		return made({ "--no-log" }, {})
	end
	function command.summary()
		--: returns(OfGitFmtMergeMsg)
		return made({ "--summary" }, {})
	end
	function command.no_summary()
		--: returns(OfGitFmtMergeMsg)
		return made({ "--no-summary" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfGitFmtMergeMsg)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.into_name(value)
		--: is(value, String)
		--: returns(OfGitFmtMergeMsg)
		return made({ "--into-name", words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfGitFmtMergeMsg)
		return made({ "--file", value.path }, { value })
	end
	M.fmt_merge_msg = command
end

--: OfGitForEachRef = { is = "git for-each-ref", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitForEachRef, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitForEachRef)
		return { is = "git for-each-ref", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitForEachRef))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "for-each-ref" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitForEachRef)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitForEachRef)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitForEachRef)
		return made({ words.checked_text(value) }, {})
	end
	function command.perl()
		--: returns(OfGitForEachRef)
		return made({ "--perl" }, {})
	end
	function command.python()
		--: returns(OfGitForEachRef)
		return made({ "--python" }, {})
	end
	function command.tcl()
		--: returns(OfGitForEachRef)
		return made({ "--tcl" }, {})
	end
	function command.stdin()
		--: returns(OfGitForEachRef)
		return made({ "--stdin" }, {})
	end
	function command.count(value)
		--: is(value, Number)
		--: returns(OfGitForEachRef)
		return made({ "--count=" .. words.text_from_number(value) }, {  })
	end
	function command.sort(value)
		--: is(value, String)
		--: returns(OfGitForEachRef)
		return made({ "--sort=" .. words.checked_text(value) }, {  })
	end
	function command.format(value)
		--: is(value, Optional(String))
		--: returns(OfGitForEachRef)
		if value then return made({ "--format=" .. words.checked_text(value) }, {  }) end return made({ "--format" }, {})
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfGitForEachRef)
		if value then return made({ "--color=" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.shell()
		--: returns(OfGitForEachRef)
		return made({ "--shell" }, {})
	end
	function command.perl_()
		--: returns(OfGitForEachRef)
		return made({ "--perl" }, {})
	end
	function command.python_()
		--: returns(OfGitForEachRef)
		return made({ "--python" }, {})
	end
	function command.tcl_()
		--: returns(OfGitForEachRef)
		return made({ "--tcl" }, {})
	end
	function command.points_at(value)
		--: is(value, String)
		--: returns(OfGitForEachRef)
		return made({ "--points-at=" .. words.checked_text(value) }, {  })
	end
	function command.merged(value)
		--: is(value, Optional(String))
		--: returns(OfGitForEachRef)
		if value then return made({ "--merged=" .. words.checked_text(value) }, {  }) end return made({ "--merged" }, {})
	end
	function command.no_merged(value)
		--: is(value, Optional(String))
		--: returns(OfGitForEachRef)
		if value then return made({ "--no-merged=" .. words.checked_text(value) }, {  }) end return made({ "--no-merged" }, {})
	end
	function command.contains(value)
		--: is(value, Optional(String))
		--: returns(OfGitForEachRef)
		if value then return made({ "--contains=" .. words.checked_text(value) }, {  }) end return made({ "--contains" }, {})
	end
	function command.no_contains(value)
		--: is(value, Optional(String))
		--: returns(OfGitForEachRef)
		if value then return made({ "--no-contains=" .. words.checked_text(value) }, {  }) end return made({ "--no-contains" }, {})
	end
	function command.ignore_case()
		--: returns(OfGitForEachRef)
		return made({ "--ignore-case" }, {})
	end
	function command.omit_empty()
		--: returns(OfGitForEachRef)
		return made({ "--omit-empty" }, {})
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfGitForEachRef)
		return made({ "--exclude=" .. words.checked_text(value) }, {  })
	end
	function command.include_root_refs()
		--: returns(OfGitForEachRef)
		return made({ "--include-root-refs" }, {})
	end
	function command.start_after(value)
		--: is(value, String)
		--: returns(OfGitForEachRef)
		return made({ "--start-after=" .. words.checked_text(value) }, {  })
	end
	M.for_each_ref = command
end

--: OfGitForEachRepo = { is = "git for-each-repo", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitForEachRepo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitForEachRepo)
		return { is = "git for-each-repo", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitForEachRepo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "for-each-repo" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitForEachRepo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitForEachRepo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitForEachRepo)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfGitForEachRepo)
		return made({ "--config=" .. words.checked_text(value) }, {  })
	end
	function command.keep_going()
		--: returns(OfGitForEachRepo)
		return made({ "--keep-going" }, {})
	end
	M.for_each_repo = command
end

--: OfGitFormatPatch = { is = "git format-patch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitFormatPatch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitFormatPatch)
		return { is = "git format-patch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitFormatPatch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "format-patch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitFormatPatch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ words.checked_text(value) }, {})
	end
	function command.output_directory()
		--: returns(OfGitFormatPatch)
		return made({ "--output-directory" }, {})
	end
	function command.no_stat()
		--: returns(OfGitFormatPatch)
		return made({ "--no-stat" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfGitFormatPatch)
		return made({ "--unified=" .. words.text_from_number(value) }, {  })
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfGitFormatPatch)
		return made({ "--output=" .. value.path }, { value })
	end
	function command.output_indicator_new(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--output-indicator-new=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_old(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--output-indicator-old=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_context(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--output-indicator-context=" .. words.checked_text(value) }, {  })
	end
	function command.indent_heuristic()
		--: returns(OfGitFormatPatch)
		return made({ "--indent-heuristic" }, {})
	end
	function command.no_indent_heuristic()
		--: returns(OfGitFormatPatch)
		return made({ "--no-indent-heuristic" }, {})
	end
	function command.minimal()
		--: returns(OfGitFormatPatch)
		return made({ "--minimal" }, {})
	end
	function command.patience()
		--: returns(OfGitFormatPatch)
		return made({ "--patience" }, {})
	end
	function command.histogram()
		--: returns(OfGitFormatPatch)
		return made({ "--histogram" }, {})
	end
	function command.anchored(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--anchored=" .. words.checked_text(value) }, {  })
	end
	function command.diff_algorithm(value)
		--: is(value, OneOf("patience", "minimal", "histogram", "myers"))
		--: returns(OfGitFormatPatch)
		return made({ "--diff-algorithm=" .. value }, {  })
	end
	function command.stat(value)
		--: is(value, Optional(String))
		--: returns(OfGitFormatPatch)
		if value then return made({ "--stat=" .. words.checked_text(value) }, {  }) end return made({ "--stat" }, {})
	end
	function command.compact_summary()
		--: returns(OfGitFormatPatch)
		return made({ "--compact-summary" }, {})
	end
	function command.numstat()
		--: returns(OfGitFormatPatch)
		return made({ "--numstat" }, {})
	end
	function command.shortstat()
		--: returns(OfGitFormatPatch)
		return made({ "--shortstat" }, {})
	end
	function command.dirstat(value)
		--: is(value, Optional(String))
		--: returns(OfGitFormatPatch)
		if value then return made({ "--dirstat=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat" }, {})
	end
	function command.cumulative()
		--: returns(OfGitFormatPatch)
		return made({ "--cumulative" }, {})
	end
	function command.dirstat_by_file(value)
		--: is(value, Optional(String))
		--: returns(OfGitFormatPatch)
		if value then return made({ "--dirstat-by-file=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat-by-file" }, {})
	end
	function command.summary()
		--: returns(OfGitFormatPatch)
		return made({ "--summary" }, {})
	end
	function command.no_renames()
		--: returns(OfGitFormatPatch)
		return made({ "--no-renames" }, {})
	end
	function command.rename_empty()
		--: returns(OfGitFormatPatch)
		return made({ "--rename-empty" }, {})
	end
	function command.no_rename_empty()
		--: returns(OfGitFormatPatch)
		return made({ "--no-rename-empty" }, {})
	end
	function command.full_index()
		--: returns(OfGitFormatPatch)
		return made({ "--full-index" }, {})
	end
	function command.binary()
		--: returns(OfGitFormatPatch)
		return made({ "--binary" }, {})
	end
	function command.abbrev(value)
		--: is(value, Optional(Number))
		--: returns(OfGitFormatPatch)
		if value then return made({ "--abbrev=" .. words.text_from_number(value) }, {  }) end return made({ "--abbrev" }, {})
	end
	function command.break_rewrites(value)
		--: is(value, Optional(String))
		--: returns(OfGitFormatPatch)
		if value then return made({ "--break-rewrites=" .. words.checked_text(value) }, {  }) end return made({ "--break-rewrites" }, {})
	end
	function command.find_renames(value)
		--: is(value, Optional(Number))
		--: returns(OfGitFormatPatch)
		if value then return made({ "--find-renames=" .. words.text_from_number(value) }, {  }) end return made({ "--find-renames" }, {})
	end
	function command.find_copies(value)
		--: is(value, Optional(Number))
		--: returns(OfGitFormatPatch)
		if value then return made({ "--find-copies=" .. words.text_from_number(value) }, {  }) end return made({ "--find-copies" }, {})
	end
	function command.find_copies_harder()
		--: returns(OfGitFormatPatch)
		return made({ "--find-copies-harder" }, {})
	end
	function command.irreversible_delete()
		--: returns(OfGitFormatPatch)
		return made({ "--irreversible-delete" }, {})
	end
	function command.l(value)
		--: is(value, Number)
		--: returns(OfGitFormatPatch)
		return made({ "-l" .. words.text_from_number(value) }, {  })
	end
	function command.O(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "-O" .. words.checked_text(value) }, {  })
	end
	function command.skip_to(value)
		--: is(value, Place)
		--: returns(OfGitFormatPatch)
		return made({ "--skip-to=" .. value.path }, { value })
	end
	function command.rotate_to(value)
		--: is(value, Place)
		--: returns(OfGitFormatPatch)
		return made({ "--rotate-to=" .. value.path }, { value })
	end
	function command.relative(value)
		--: is(value, Optional(Place))
		--: returns(OfGitFormatPatch)
		if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {})
	end
	function command.no_relative()
		--: returns(OfGitFormatPatch)
		return made({ "--no-relative" }, {})
	end
	function command.text_()
		--: returns(OfGitFormatPatch)
		return made({ "--text" }, {})
	end
	function command.ignore_cr_at_eol()
		--: returns(OfGitFormatPatch)
		return made({ "--ignore-cr-at-eol" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfGitFormatPatch)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfGitFormatPatch)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfGitFormatPatch)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfGitFormatPatch)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_matching_lines(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--ignore-matching-lines=" .. words.checked_text(value) }, {  })
	end
	function command.inter_hunk_context(value)
		--: is(value, Number)
		--: returns(OfGitFormatPatch)
		return made({ "--inter-hunk-context=" .. words.text_from_number(value) }, {  })
	end
	function command.function_context()
		--: returns(OfGitFormatPatch)
		return made({ "--function-context" }, {})
	end
	function command.ext_diff()
		--: returns(OfGitFormatPatch)
		return made({ "--ext-diff" }, {})
	end
	function command.no_ext_diff()
		--: returns(OfGitFormatPatch)
		return made({ "--no-ext-diff" }, {})
	end
	function command.textconv()
		--: returns(OfGitFormatPatch)
		return made({ "--textconv" }, {})
	end
	function command.no_textconv()
		--: returns(OfGitFormatPatch)
		return made({ "--no-textconv" }, {})
	end
	function command.ignore_submodules(value)
		--: is(value, Optional(OneOf("none", "untracked", "dirty", "all")))
		--: returns(OfGitFormatPatch)
		if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {})
	end
	function command.src_prefix(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--src-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.dst_prefix(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--dst-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.no_prefix()
		--: returns(OfGitFormatPatch)
		return made({ "--no-prefix" }, {})
	end
	function command.default_prefix()
		--: returns(OfGitFormatPatch)
		return made({ "--default-prefix" }, {})
	end
	function command.line_prefix(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--line-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.ita_invisible_in_index()
		--: returns(OfGitFormatPatch)
		return made({ "--ita-invisible-in-index" }, {})
	end
	function command.max_depth(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--max-depth=" .. words.checked_text(value) }, {  })
	end
	function command.output_directory_(value)
		--: is(value, Place)
		--: returns(OfGitFormatPatch)
		return made({ "--output-directory=" .. value.path }, { value })
	end
	function command.numbered()
		--: returns(OfGitFormatPatch)
		return made({ "--numbered" }, {})
	end
	function command.no_numbered()
		--: returns(OfGitFormatPatch)
		return made({ "--no-numbered" }, {})
	end
	function command.start_number(value)
		--: is(value, Number)
		--: returns(OfGitFormatPatch)
		return made({ "--start-number", words.text_from_number(value) }, {  })
	end
	function command.numbered_files()
		--: returns(OfGitFormatPatch)
		return made({ "--numbered-files" }, {})
	end
	function command.keep_subject()
		--: returns(OfGitFormatPatch)
		return made({ "--keep-subject" }, {})
	end
	function command.signoff()
		--: returns(OfGitFormatPatch)
		return made({ "--signoff" }, {})
	end
	function command.stdout()
		--: returns(OfGitFormatPatch)
		return made({ "--stdout" }, {})
	end
	function command.attach(value)
		--: is(value, Optional(String))
		--: returns(OfGitFormatPatch)
		if value then return made({ "--attach=" .. words.checked_text(value) }, {  }) end return made({ "--attach" }, {})
	end
	function command.no_attach()
		--: returns(OfGitFormatPatch)
		return made({ "--no-attach" }, {})
	end
	function command.inline(value)
		--: is(value, Optional(String))
		--: returns(OfGitFormatPatch)
		if value then return made({ "--inline=" .. words.checked_text(value) }, {  }) end return made({ "--inline" }, {})
	end
	function command.thread(value)
		--: is(value, Optional(String))
		--: returns(OfGitFormatPatch)
		if value then return made({ "--thread=" .. words.checked_text(value) }, {  }) end return made({ "--thread" }, {})
	end
	function command.no_thread()
		--: returns(OfGitFormatPatch)
		return made({ "--no-thread" }, {})
	end
	function command.in_reply_to(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--in-reply-to=" .. words.checked_text(value) }, {  })
	end
	function command.ignore_if_in_upstream()
		--: returns(OfGitFormatPatch)
		return made({ "--ignore-if-in-upstream" }, {})
	end
	function command.always()
		--: returns(OfGitFormatPatch)
		return made({ "--always" }, {})
	end
	function command.cover_from_description(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--cover-from-description=" .. words.checked_text(value) }, {  })
	end
	function command.description_file(value)
		--: is(value, Place)
		--: returns(OfGitFormatPatch)
		return made({ "--description-file=" .. value.path }, { value })
	end
	function command.subject_prefix(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--subject-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.filename_max_length(value)
		--: is(value, Number)
		--: returns(OfGitFormatPatch)
		return made({ "--filename-max-length=" .. words.text_from_number(value) }, {  })
	end
	function command.rfc(value)
		--: is(value, Optional(String))
		--: returns(OfGitFormatPatch)
		if value then return made({ "--rfc=" .. words.checked_text(value) }, {  }) end return made({ "--rfc" }, {})
	end
	function command.reroll_count(value)
		--: is(value, Number)
		--: returns(OfGitFormatPatch)
		return made({ "--reroll-count=" .. words.text_from_number(value) }, {  })
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--to=" .. words.checked_text(value) }, {  })
	end
	function command.cc(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--cc=" .. words.checked_text(value) }, {  })
	end
	function command.from()
		--: returns(OfGitFormatPatch)
		return made({ "--from" }, {})
	end
	function command.from_(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--from=" .. words.checked_text(value) }, {  })
	end
	function command.force_in_body_from()
		--: returns(OfGitFormatPatch)
		return made({ "--force-in-body-from" }, {})
	end
	function command.no_force_in_body_from()
		--: returns(OfGitFormatPatch)
		return made({ "--no-force-in-body-from" }, {})
	end
	function command.add_header(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--add-header=" .. words.checked_text(value) }, {  })
	end
	function command.cover_letter()
		--: returns(OfGitFormatPatch)
		return made({ "--cover-letter" }, {})
	end
	function command.no_cover_letter()
		--: returns(OfGitFormatPatch)
		return made({ "--no-cover-letter" }, {})
	end
	function command.commit_list_format(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--commit-list-format=" .. words.checked_text(value) }, {  })
	end
	function command.encode_email_headers()
		--: returns(OfGitFormatPatch)
		return made({ "--encode-email-headers" }, {})
	end
	function command.no_encode_email_headers()
		--: returns(OfGitFormatPatch)
		return made({ "--no-encode-email-headers" }, {})
	end
	function command.interdiff(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--interdiff=" .. words.checked_text(value) }, {  })
	end
	function command.range_diff(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--range-diff=" .. words.checked_text(value) }, {  })
	end
	function command.creation_factor(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--creation-factor=" .. words.checked_text(value) }, {  })
	end
	function command.notes(value)
		--: is(value, Optional(String))
		--: returns(OfGitFormatPatch)
		if value then return made({ "--notes=" .. words.checked_text(value) }, {  }) end return made({ "--notes" }, {})
	end
	function command.no_notes()
		--: returns(OfGitFormatPatch)
		return made({ "--no-notes" }, {})
	end
	function command.signature(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--signature=" .. words.checked_text(value) }, {  })
	end
	function command.no_signature()
		--: returns(OfGitFormatPatch)
		return made({ "--no-signature" }, {})
	end
	function command.signature_file(value)
		--: is(value, Place)
		--: returns(OfGitFormatPatch)
		return made({ "--signature-file=" .. value.path }, { value })
	end
	function command.suffix(value)
		--: is(value, String)
		--: returns(OfGitFormatPatch)
		return made({ "--suffix=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfGitFormatPatch)
		return made({ "--quiet" }, {})
	end
	function command.no_binary()
		--: returns(OfGitFormatPatch)
		return made({ "--no-binary" }, {})
	end
	function command.zero_commit()
		--: returns(OfGitFormatPatch)
		return made({ "--zero-commit" }, {})
	end
	function command.no_base()
		--: returns(OfGitFormatPatch)
		return made({ "--no-base" }, {})
	end
	function command.base(value)
		--: is(value, Optional(String))
		--: returns(OfGitFormatPatch)
		if value then return made({ "--base=" .. words.checked_text(value) }, {  }) end return made({ "--base" }, {})
	end
	function command.root()
		--: returns(OfGitFormatPatch)
		return made({ "--root" }, {})
	end
	function command.progress()
		--: returns(OfGitFormatPatch)
		return made({ "--progress" }, {})
	end
	M.format_patch = command
end

--: OfGitFsck = { is = "git fsck", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitFsck, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitFsck)
		return { is = "git fsck", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitFsck))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "fsck" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitFsck)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitFsck)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitFsck)
		return made({ words.checked_text(value) }, {})
	end
	function command.unreachable()
		--: returns(OfGitFsck)
		return made({ "--unreachable" }, {})
	end
	function command.dangling()
		--: returns(OfGitFsck)
		return made({ "--dangling" }, {})
	end
	function command.no_dangling()
		--: returns(OfGitFsck)
		return made({ "--no-dangling" }, {})
	end
	function command.root()
		--: returns(OfGitFsck)
		return made({ "--root" }, {})
	end
	function command.tags()
		--: returns(OfGitFsck)
		return made({ "--tags" }, {})
	end
	function command.cache()
		--: returns(OfGitFsck)
		return made({ "--cache" }, {})
	end
	function command.no_reflogs()
		--: returns(OfGitFsck)
		return made({ "--no-reflogs" }, {})
	end
	function command.full()
		--: returns(OfGitFsck)
		return made({ "--full" }, {})
	end
	function command.connectivity_only()
		--: returns(OfGitFsck)
		return made({ "--connectivity-only" }, {})
	end
	function command.strict()
		--: returns(OfGitFsck)
		return made({ "--strict" }, {})
	end
	function command.verbose()
		--: returns(OfGitFsck)
		return made({ "--verbose" }, {})
	end
	function command.lost_found()
		--: returns(OfGitFsck)
		return made({ "--lost-found" }, {})
	end
	function command.name_objects()
		--: returns(OfGitFsck)
		return made({ "--name-objects" }, {})
	end
	function command.progress()
		--: returns(OfGitFsck)
		return made({ "--progress" }, {})
	end
	function command.no_progress()
		--: returns(OfGitFsck)
		return made({ "--no-progress" }, {})
	end
	function command.references()
		--: returns(OfGitFsck)
		return made({ "--references" }, {})
	end
	function command.no_references()
		--: returns(OfGitFsck)
		return made({ "--no-references" }, {})
	end
	M.fsck = command
end

--: OfGitFsckObjects = { is = "git fsck-objects", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitFsckObjects, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitFsckObjects)
		return { is = "git fsck-objects", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitFsckObjects))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "fsck-objects" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitFsckObjects)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitFsckObjects)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitFsckObjects)
		return made({ words.checked_text(value) }, {})
	end
	M.fsck_objects = command
end

--: OfGitGc = { is = "git gc", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitGc, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitGc)
		return { is = "git gc", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitGc))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "gc" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitGc)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitGc)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitGc)
		return made({ words.checked_text(value) }, {})
	end
	function command.aggressive()
		--: returns(OfGitGc)
		return made({ "--aggressive" }, {})
	end
	function command.auto()
		--: returns(OfGitGc)
		return made({ "--auto" }, {})
	end
	function command.detach()
		--: returns(OfGitGc)
		return made({ "--detach" }, {})
	end
	function command.no_detach()
		--: returns(OfGitGc)
		return made({ "--no-detach" }, {})
	end
	function command.cruft()
		--: returns(OfGitGc)
		return made({ "--cruft" }, {})
	end
	function command.no_cruft()
		--: returns(OfGitGc)
		return made({ "--no-cruft" }, {})
	end
	function command.max_cruft_size(value)
		--: is(value, Number)
		--: returns(OfGitGc)
		return made({ "--max-cruft-size=" .. words.text_from_number(value) }, {  })
	end
	function command.expire_to(value)
		--: is(value, Place)
		--: returns(OfGitGc)
		return made({ "--expire-to=" .. value.path }, { value })
	end
	function command.prune(value)
		--: is(value, String)
		--: returns(OfGitGc)
		return made({ "--prune=" .. words.checked_text(value) }, {  })
	end
	function command.no_prune()
		--: returns(OfGitGc)
		return made({ "--no-prune" }, {})
	end
	function command.quiet()
		--: returns(OfGitGc)
		return made({ "--quiet" }, {})
	end
	function command.force()
		--: returns(OfGitGc)
		return made({ "--force" }, {})
	end
	function command.keep_largest_pack()
		--: returns(OfGitGc)
		return made({ "--keep-largest-pack" }, {})
	end
	M.gc = command
end

--: OfGitGetTarCommitId = { is = "git get-tar-commit-id", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitGetTarCommitId, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitGetTarCommitId)
		return { is = "git get-tar-commit-id", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitGetTarCommitId))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "get-tar-commit-id" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitGetTarCommitId)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitGetTarCommitId)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitGetTarCommitId)
		return made({ words.checked_text(value) }, {})
	end
	M.get_tar_commit_id = command
end

--: OfGitGrep = { is = "git grep", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitGrep, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitGrep)
		return { is = "git grep", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitGrep))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "grep" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitGrep)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitGrep)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitGrep)
		return made({ words.checked_text(value) }, {})
	end
	function command.text_()
		--: returns(OfGitGrep)
		return made({ "--text" }, {})
	end
	function command.ignore_case()
		--: returns(OfGitGrep)
		return made({ "--ignore-case" }, {})
	end
	function command.word_regexp()
		--: returns(OfGitGrep)
		return made({ "--word-regexp" }, {})
	end
	function command.cached()
		--: returns(OfGitGrep)
		return made({ "--cached" }, {})
	end
	function command.untracked()
		--: returns(OfGitGrep)
		return made({ "--untracked" }, {})
	end
	function command.no_index()
		--: returns(OfGitGrep)
		return made({ "--no-index" }, {})
	end
	function command.no_exclude_standard()
		--: returns(OfGitGrep)
		return made({ "--no-exclude-standard" }, {})
	end
	function command.exclude_standard()
		--: returns(OfGitGrep)
		return made({ "--exclude-standard" }, {})
	end
	function command.recurse_submodules()
		--: returns(OfGitGrep)
		return made({ "--recurse-submodules" }, {})
	end
	function command.text__()
		--: returns(OfGitGrep)
		return made({ "--text" }, {})
	end
	function command.textconv()
		--: returns(OfGitGrep)
		return made({ "--textconv" }, {})
	end
	function command.no_textconv()
		--: returns(OfGitGrep)
		return made({ "--no-textconv" }, {})
	end
	function command.ignore_case_()
		--: returns(OfGitGrep)
		return made({ "--ignore-case" }, {})
	end
	function command.I()
		--: returns(OfGitGrep)
		return made({ "-I" }, {})
	end
	function command.max_depth(value)
		--: is(value, String)
		--: returns(OfGitGrep)
		return made({ "--max-depth", words.checked_text(value) }, {  })
	end
	function command.recursive()
		--: returns(OfGitGrep)
		return made({ "--recursive" }, {})
	end
	function command.no_recursive()
		--: returns(OfGitGrep)
		return made({ "--no-recursive" }, {})
	end
	function command.word_regexp_()
		--: returns(OfGitGrep)
		return made({ "--word-regexp" }, {})
	end
	function command.invert_match()
		--: returns(OfGitGrep)
		return made({ "--invert-match" }, {})
	end
	function command.h()
		--: returns(OfGitGrep)
		return made({ "-h" }, {})
	end
	function command.H()
		--: returns(OfGitGrep)
		return made({ "-H" }, {})
	end
	function command.full_name()
		--: returns(OfGitGrep)
		return made({ "--full-name" }, {})
	end
	function command.extended_regexp()
		--: returns(OfGitGrep)
		return made({ "--extended-regexp" }, {})
	end
	function command.basic_regexp()
		--: returns(OfGitGrep)
		return made({ "--basic-regexp" }, {})
	end
	function command.perl_regexp()
		--: returns(OfGitGrep)
		return made({ "--perl-regexp" }, {})
	end
	function command.fixed_strings()
		--: returns(OfGitGrep)
		return made({ "--fixed-strings" }, {})
	end
	function command.line_number()
		--: returns(OfGitGrep)
		return made({ "--line-number" }, {})
	end
	function command.column()
		--: returns(OfGitGrep)
		return made({ "--column" }, {})
	end
	function command.files_with_matches()
		--: returns(OfGitGrep)
		return made({ "--files-with-matches" }, {})
	end
	function command.name_only()
		--: returns(OfGitGrep)
		return made({ "--name-only" }, {})
	end
	function command.files_without_match()
		--: returns(OfGitGrep)
		return made({ "--files-without-match" }, {})
	end
	function command.open_files_in_pager(value)
		--: is(value, Optional(String))
		--: returns(OfGitGrep)
		if value then return made({ "--open-files-in-pager=" .. words.checked_text(value) }, {  }) end return made({ "--open-files-in-pager" }, {})
	end
	function command.null()
		--: returns(OfGitGrep)
		return made({ "--null" }, {})
	end
	function command.only_matching()
		--: returns(OfGitGrep)
		return made({ "--only-matching" }, {})
	end
	function command.count()
		--: returns(OfGitGrep)
		return made({ "--count" }, {})
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfGitGrep)
		if value then return made({ "--color=" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.no_color()
		--: returns(OfGitGrep)
		return made({ "--no-color" }, {})
	end
	function command.break_()
		--: returns(OfGitGrep)
		return made({ "--break" }, {})
	end
	function command.heading()
		--: returns(OfGitGrep)
		return made({ "--heading" }, {})
	end
	function command.show_function()
		--: returns(OfGitGrep)
		return made({ "--show-function" }, {})
	end
	function command.context(value)
		--: is(value, Number)
		--: returns(OfGitGrep)
		return made({ "--context", words.text_from_number(value) }, {  })
	end
	function command.after_context(value)
		--: is(value, Number)
		--: returns(OfGitGrep)
		return made({ "--after-context", words.text_from_number(value) }, {  })
	end
	function command.before_context(value)
		--: is(value, Number)
		--: returns(OfGitGrep)
		return made({ "--before-context", words.text_from_number(value) }, {  })
	end
	function command.function_context()
		--: returns(OfGitGrep)
		return made({ "--function-context" }, {})
	end
	function command.max_count(value)
		--: is(value, Number)
		--: returns(OfGitGrep)
		return made({ "--max-count", words.text_from_number(value) }, {  })
	end
	function command.threads(value)
		--: is(value, Number)
		--: returns(OfGitGrep)
		return made({ "--threads", words.text_from_number(value) }, {  })
	end
	function command.f(value)
		--: is(value, Place)
		--: returns(OfGitGrep)
		return made({ "-f", value.path }, { value })
	end
	function command.e()
		--: returns(OfGitGrep)
		return made({ "-e" }, {})
	end
	function command.and_()
		--: returns(OfGitGrep)
		return made({ "--and" }, {})
	end
	function command.or_()
		--: returns(OfGitGrep)
		return made({ "--or" }, {})
	end
	function command.not_(value)
		--: is(value, String)
		--: returns(OfGitGrep)
		return made({ "--not" .. words.checked_text(value) }, {  })
	end
	function command.all_match()
		--: returns(OfGitGrep)
		return made({ "--all-match" }, {})
	end
	function command.quiet()
		--: returns(OfGitGrep)
		return made({ "--quiet" }, {})
	end
	M.grep = command
end

--: OfGitGui = { is = "git gui", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitGui, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitGui)
		return { is = "git gui", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitGui))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "gui" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitGui)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitGui)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitGui)
		return made({ words.checked_text(value) }, {})
	end
	M.gui = command
end

--: OfGitHashObject = { is = "git hash-object", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitHashObject, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitHashObject)
		return { is = "git hash-object", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitHashObject))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "hash-object" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitHashObject)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitHashObject)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitHashObject)
		return made({ words.checked_text(value) }, {})
	end
	function command.t(value)
		--: is(value, String)
		--: returns(OfGitHashObject)
		return made({ "-t", words.checked_text(value) }, {  })
	end
	function command.w()
		--: returns(OfGitHashObject)
		return made({ "-w" }, {})
	end
	function command.stdin()
		--: returns(OfGitHashObject)
		return made({ "--stdin" }, {})
	end
	function command.stdin_paths()
		--: returns(OfGitHashObject)
		return made({ "--stdin-paths" }, {})
	end
	function command.path_(value)
		--: is(value, Place)
		--: returns(OfGitHashObject)
		return made({ "--path=" .. value.path }, { value })
	end
	function command.no_filters()
		--: returns(OfGitHashObject)
		return made({ "--no-filters" }, {})
	end
	function command.literally()
		--: returns(OfGitHashObject)
		return made({ "--literally" }, {})
	end
	M.hash_object = command
end

--: OfGitHelp = { is = "git help", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitHelp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitHelp)
		return { is = "git help", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitHelp))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "help" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitHelp)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitHelp)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitHelp)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfGitHelp)
		return made({ "--all" }, {})
	end
	function command.info()
		--: returns(OfGitHelp)
		return made({ "--info" }, {})
	end
	function command.man()
		--: returns(OfGitHelp)
		return made({ "--man" }, {})
	end
	function command.web()
		--: returns(OfGitHelp)
		return made({ "--web" }, {})
	end
	function command.guides()
		--: returns(OfGitHelp)
		return made({ "--guides" }, {})
	end
	function command.config()
		--: returns(OfGitHelp)
		return made({ "--config" }, {})
	end
	function command.all_()
		--: returns(OfGitHelp)
		return made({ "--all" }, {})
	end
	function command.no_external_commands()
		--: returns(OfGitHelp)
		return made({ "--no-external-commands" }, {})
	end
	function command.no_aliases()
		--: returns(OfGitHelp)
		return made({ "--no-aliases" }, {})
	end
	function command.verbose()
		--: returns(OfGitHelp)
		return made({ "--verbose" }, {})
	end
	function command.config_()
		--: returns(OfGitHelp)
		return made({ "--config" }, {})
	end
	function command.guides_()
		--: returns(OfGitHelp)
		return made({ "--guides" }, {})
	end
	function command.user_interfaces()
		--: returns(OfGitHelp)
		return made({ "--user-interfaces" }, {})
	end
	function command.developer_interfaces()
		--: returns(OfGitHelp)
		return made({ "--developer-interfaces" }, {})
	end
	function command.info_()
		--: returns(OfGitHelp)
		return made({ "--info" }, {})
	end
	function command.man_()
		--: returns(OfGitHelp)
		return made({ "--man" }, {})
	end
	function command.web_()
		--: returns(OfGitHelp)
		return made({ "--web" }, {})
	end
	M.help = command
end

--: OfGitHistory = { is = "git history", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitHistory, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitHistory)
		return { is = "git history", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitHistory))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "history" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitHistory)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitHistory)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitHistory)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfGitHistory)
		return made({ "--dry-run" }, {})
	end
	function command.reedit_message()
		--: returns(OfGitHistory)
		return made({ "--reedit-message" }, {})
	end
	function command.empty(value)
		--: is(value, OneOf("drop", "keep", "abort"))
		--: returns(OfGitHistory)
		return made({ "--empty=" .. value }, {  })
	end
	function command.update_refs(value)
		--: is(value, OneOf("branches", "head"))
		--: returns(OfGitHistory)
		return made({ "--update-refs=" .. value }, {  })
	end
	M.history = command
end

--: OfGitHistoryDrop = { is = "git history drop", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitHistoryDrop, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitHistoryDrop)
		return { is = "git history drop", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitHistoryDrop))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "history", "drop" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitHistoryDrop)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitHistoryDrop)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitHistoryDrop)
		return made({ words.checked_text(value) }, {})
	end
	M.history_drop = command
end

--: OfGitHistoryFixup = { is = "git history fixup", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitHistoryFixup, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitHistoryFixup)
		return { is = "git history fixup", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitHistoryFixup))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "history", "fixup" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitHistoryFixup)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitHistoryFixup)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitHistoryFixup)
		return made({ words.checked_text(value) }, {})
	end
	M.history_fixup = command
end

--: OfGitHistoryReword = { is = "git history reword", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitHistoryReword, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitHistoryReword)
		return { is = "git history reword", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitHistoryReword))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "history", "reword" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitHistoryReword)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitHistoryReword)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitHistoryReword)
		return made({ words.checked_text(value) }, {})
	end
	M.history_reword = command
end

--: OfGitHistorySplit = { is = "git history split", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitHistorySplit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitHistorySplit)
		return { is = "git history split", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitHistorySplit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "history", "split" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitHistorySplit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitHistorySplit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitHistorySplit)
		return made({ words.checked_text(value) }, {})
	end
	M.history_split = command
end

--: OfGitHook = { is = "git hook", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitHook, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitHook)
		return { is = "git hook", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitHook))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "hook" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitHook)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitHook)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitHook)
		return made({ words.checked_text(value) }, {})
	end
	function command.jobs()
		--: returns(OfGitHook)
		return made({ "--jobs" }, {})
	end
	function command.allow_unknown_hook_name()
		--: returns(OfGitHook)
		return made({ "--allow-unknown-hook-name" }, {})
	end
	function command.to_stdin(value)
		--: is(value, Place)
		--: returns(OfGitHook)
		return made({ "--to-stdin=" .. value.path }, { value })
	end
	function command.ignore_missing()
		--: returns(OfGitHook)
		return made({ "--ignore-missing" }, {})
	end
	function command.z()
		--: returns(OfGitHook)
		return made({ "-z" }, {})
	end
	function command.show_scope()
		--: returns(OfGitHook)
		return made({ "--show-scope" }, {})
	end
	function command.jobs_()
		--: returns(OfGitHook)
		return made({ "--jobs" }, {})
	end
	M.hook = command
end

--: OfGitHookList = { is = "git hook list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitHookList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitHookList)
		return { is = "git hook list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitHookList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "hook", "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitHookList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitHookList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitHookList)
		return made({ words.checked_text(value) }, {})
	end
	function command.z()
		--: returns(OfGitHookList)
		return made({ "-z" }, {})
	end
	function command.show_scope()
		--: returns(OfGitHookList)
		return made({ "--show-scope" }, {})
	end
	M.hook_list = command
end

--: OfGitHttpBackend = { is = "git http-backend", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitHttpBackend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitHttpBackend)
		return { is = "git http-backend", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitHttpBackend))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "http-backend" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitHttpBackend)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitHttpBackend)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitHttpBackend)
		return made({ words.checked_text(value) }, {})
	end
	M.http_backend = command
end

--: OfGitHttpBackendHttpBackend = { is = "git http-backend http-backend", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitHttpBackendHttpBackend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitHttpBackendHttpBackend)
		return { is = "git http-backend http-backend", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitHttpBackendHttpBackend))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "http-backend", "http-backend" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitHttpBackendHttpBackend)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitHttpBackendHttpBackend)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitHttpBackendHttpBackend)
		return made({ words.checked_text(value) }, {})
	end
	M.http_backend_http_backend = command
end

--: OfGitHttpFetch = { is = "git http-fetch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitHttpFetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitHttpFetch)
		return { is = "git http-fetch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitHttpFetch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "http-fetch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitHttpFetch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitHttpFetch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitHttpFetch)
		return made({ words.checked_text(value) }, {})
	end
	function command.c()
		--: returns(OfGitHttpFetch)
		return made({ "-c" }, {})
	end
	function command.t()
		--: returns(OfGitHttpFetch)
		return made({ "-t" }, {})
	end
	function command.d()
		--: returns(OfGitHttpFetch)
		return made({ "-d" }, {})
	end
	function command.a()
		--: returns(OfGitHttpFetch)
		return made({ "-a" }, {})
	end
	function command.c_()
		--: returns(OfGitHttpFetch)
		return made({ "-c" }, {})
	end
	function command.t_()
		--: returns(OfGitHttpFetch)
		return made({ "-t" }, {})
	end
	function command.v()
		--: returns(OfGitHttpFetch)
		return made({ "-v" }, {})
	end
	function command.w(value)
		--: is(value, Place)
		--: returns(OfGitHttpFetch)
		return made({ "-w", value.path }, { value })
	end
	function command.stdin()
		--: returns(OfGitHttpFetch)
		return made({ "--stdin" }, {})
	end
	function command.packfile(value)
		--: is(value, String)
		--: returns(OfGitHttpFetch)
		return made({ "--packfile=" .. words.checked_text(value) }, {  })
	end
	function command.index_pack_arg(value)
		--: is(value, String)
		--: returns(OfGitHttpFetch)
		return made({ "--index-pack-arg=" .. words.checked_text(value) }, {  })
	end
	function command.recover()
		--: returns(OfGitHttpFetch)
		return made({ "--recover" }, {})
	end
	M.http_fetch = command
end

--: OfGitHttpPush = { is = "git http-push", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitHttpPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitHttpPush)
		return { is = "git http-push", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitHttpPush))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "http-push" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitHttpPush)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitHttpPush)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitHttpPush)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfGitHttpPush)
		return made({ "--all" }, {})
	end
	function command.force()
		--: returns(OfGitHttpPush)
		return made({ "--force" }, {})
	end
	function command.dry_run()
		--: returns(OfGitHttpPush)
		return made({ "--dry-run" }, {})
	end
	function command.verbose()
		--: returns(OfGitHttpPush)
		return made({ "--verbose" }, {})
	end
	function command.d()
		--: returns(OfGitHttpPush)
		return made({ "-d" }, {})
	end
	function command.D()
		--: returns(OfGitHttpPush)
		return made({ "-D" }, {})
	end
	M.http_push = command
end

--: OfGitImapSend = { is = "git imap-send", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitImapSend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitImapSend)
		return { is = "git imap-send", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitImapSend))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "imap-send" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitImapSend)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitImapSend)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitImapSend)
		return made({ words.checked_text(value) }, {})
	end
	function command.folder()
		--: returns(OfGitImapSend)
		return made({ "--folder" }, {})
	end
	function command.verbose()
		--: returns(OfGitImapSend)
		return made({ "--verbose" }, {})
	end
	function command.quiet()
		--: returns(OfGitImapSend)
		return made({ "--quiet" }, {})
	end
	function command.folder_(value)
		--: is(value, Place)
		--: returns(OfGitImapSend)
		return made({ "--folder=" .. value.path }, { value })
	end
	function command.curl()
		--: returns(OfGitImapSend)
		return made({ "--curl" }, {})
	end
	function command.no_curl()
		--: returns(OfGitImapSend)
		return made({ "--no-curl" }, {})
	end
	function command.draft()
		--: returns(OfGitImapSend)
		return made({ "--draft" }, {})
	end
	function command.no_draft()
		--: returns(OfGitImapSend)
		return made({ "--no-draft" }, {})
	end
	function command.list()
		--: returns(OfGitImapSend)
		return made({ "--list" }, {})
	end
	M.imap_send = command
end

--: OfGitIndexPack = { is = "git index-pack", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitIndexPack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitIndexPack)
		return { is = "git index-pack", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitIndexPack))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "index-pack" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitIndexPack)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitIndexPack)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitIndexPack)
		return made({ words.checked_text(value) }, {})
	end
	function command.v()
		--: returns(OfGitIndexPack)
		return made({ "-v" }, {})
	end
	function command.o(value)
		--: is(value, Place)
		--: returns(OfGitIndexPack)
		return made({ "-o", value.path }, { value })
	end
	function command.rev_index()
		--: returns(OfGitIndexPack)
		return made({ "--rev-index" }, {})
	end
	function command.no_rev_index()
		--: returns(OfGitIndexPack)
		return made({ "--no-rev-index" }, {})
	end
	function command.stdin()
		--: returns(OfGitIndexPack)
		return made({ "--stdin" }, {})
	end
	function command.fix_thin()
		--: returns(OfGitIndexPack)
		return made({ "--fix-thin" }, {})
	end
	function command.keep()
		--: returns(OfGitIndexPack)
		return made({ "--keep" }, {})
	end
	function command.index_version(value)
		--: is(value, String)
		--: returns(OfGitIndexPack)
		return made({ "--index-version=" .. words.checked_text(value) }, {  })
	end
	function command.strict(value)
		--: is(value, Optional(String))
		--: returns(OfGitIndexPack)
		if value then return made({ "--strict=" .. words.checked_text(value) }, {  }) end return made({ "--strict" }, {})
	end
	function command.progress_title()
		--: returns(OfGitIndexPack)
		return made({ "--progress-title" }, {})
	end
	function command.check_self_contained_and_connected()
		--: returns(OfGitIndexPack)
		return made({ "--check-self-contained-and-connected" }, {})
	end
	function command.fsck_objects(value)
		--: is(value, Optional(String))
		--: returns(OfGitIndexPack)
		if value then return made({ "--fsck-objects=" .. words.checked_text(value) }, {  }) end return made({ "--fsck-objects" }, {})
	end
	function command.threads(value)
		--: is(value, Number)
		--: returns(OfGitIndexPack)
		return made({ "--threads=" .. words.text_from_number(value) }, {  })
	end
	function command.max_input_size(value)
		--: is(value, String)
		--: returns(OfGitIndexPack)
		return made({ "--max-input-size=" .. words.checked_text(value) }, {  })
	end
	function command.object_format(value)
		--: is(value, String)
		--: returns(OfGitIndexPack)
		return made({ "--object-format=" .. words.checked_text(value) }, {  })
	end
	function command.promisor(value)
		--: is(value, Optional(String))
		--: returns(OfGitIndexPack)
		if value then return made({ "--promisor=" .. words.checked_text(value) }, {  }) end return made({ "--promisor" }, {})
	end
	M.index_pack = command
end

--: OfGitInit = { is = "git init", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitInit)
		return { is = "git init", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitInit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "init" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitInit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitInit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitInit)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfGitInit)
		return made({ "--quiet" }, {})
	end
	function command.quiet_()
		--: returns(OfGitInit)
		return made({ "--quiet" }, {})
	end
	function command.bare()
		--: returns(OfGitInit)
		return made({ "--bare" }, {})
	end
	function command.object_format(value)
		--: is(value, String)
		--: returns(OfGitInit)
		return made({ "--object-format=" .. words.checked_text(value) }, {  })
	end
	function command.ref_format(value)
		--: is(value, String)
		--: returns(OfGitInit)
		return made({ "--ref-format=" .. words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, Place)
		--: returns(OfGitInit)
		return made({ "--template=" .. value.path }, { value })
	end
	function command.separate_git_dir(value)
		--: is(value, Place)
		--: returns(OfGitInit)
		return made({ "--separate-git-dir=" .. value.path }, { value })
	end
	function command.initial_branch(value)
		--: is(value, String)
		--: returns(OfGitInit)
		return made({ "--initial-branch=" .. words.checked_text(value) }, {  })
	end
	function command.shared(value)
		--: is(value, Optional(String))
		--: returns(OfGitInit)
		if value then return made({ "--shared=" .. words.checked_text(value) }, {  }) end return made({ "--shared" }, {})
	end
	M.init = command
end

--: OfGitInitDb = { is = "git init-db", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitInitDb, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitInitDb)
		return { is = "git init-db", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitInitDb))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "init-db" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitInitDb)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitInitDb)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitInitDb)
		return made({ words.checked_text(value) }, {})
	end
	function command.q()
		--: returns(OfGitInitDb)
		return made({ "-q" }, {})
	end
	function command.quiet()
		--: returns(OfGitInitDb)
		return made({ "--quiet" }, {})
	end
	function command.bare()
		--: returns(OfGitInitDb)
		return made({ "--bare" }, {})
	end
	function command.template(value)
		--: is(value, Place)
		--: returns(OfGitInitDb)
		return made({ "--template=" .. value.path }, { value })
	end
	function command.separate_git_dir(value)
		--: is(value, Place)
		--: returns(OfGitInitDb)
		return made({ "--separate-git-dir", value.path }, { value })
	end
	function command.shared(value)
		--: is(value, Optional(String))
		--: returns(OfGitInitDb)
		if value then return made({ "--shared=" .. words.checked_text(value) }, {  }) end return made({ "--shared" }, {})
	end
	M.init_db = command
end

--: OfGitInstaweb = { is = "git instaweb", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitInstaweb, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitInstaweb)
		return { is = "git instaweb", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitInstaweb))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "instaweb" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitInstaweb)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitInstaweb)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitInstaweb)
		return made({ words.checked_text(value) }, {})
	end
	function command.local_()
		--: returns(OfGitInstaweb)
		return made({ "--local" }, {})
	end
	function command.httpd(value)
		--: is(value, String)
		--: returns(OfGitInstaweb)
		return made({ "--httpd=" .. words.checked_text(value) }, {  })
	end
	function command.port(value)
		--: is(value, String)
		--: returns(OfGitInstaweb)
		return made({ "--port=" .. words.checked_text(value) }, {  })
	end
	function command.start()
		--: returns(OfGitInstaweb)
		return made({ "--start" }, {})
	end
	function command.stop()
		--: returns(OfGitInstaweb)
		return made({ "--stop" }, {})
	end
	function command.restart()
		--: returns(OfGitInstaweb)
		return made({ "--restart" }, {})
	end
	function command.local__()
		--: returns(OfGitInstaweb)
		return made({ "--local" }, {})
	end
	function command.httpd_()
		--: returns(OfGitInstaweb)
		return made({ "--httpd" }, {})
	end
	function command.module_path()
		--: returns(OfGitInstaweb)
		return made({ "--module-path" }, {})
	end
	function command.port_()
		--: returns(OfGitInstaweb)
		return made({ "--port" }, {})
	end
	function command.browser()
		--: returns(OfGitInstaweb)
		return made({ "--browser" }, {})
	end
	M.instaweb = command
end

--: OfGitInterpretTrailers = { is = "git interpret-trailers", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitInterpretTrailers, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitInterpretTrailers)
		return { is = "git interpret-trailers", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitInterpretTrailers))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "interpret-trailers" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitInterpretTrailers)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitInterpretTrailers)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitInterpretTrailers)
		return made({ words.checked_text(value) }, {})
	end
	function command.in_place()
		--: returns(OfGitInterpretTrailers)
		return made({ "--in-place" }, {})
	end
	function command.no_in_place()
		--: returns(OfGitInterpretTrailers)
		return made({ "--no-in-place" }, {})
	end
	function command.trim_empty()
		--: returns(OfGitInterpretTrailers)
		return made({ "--trim-empty" }, {})
	end
	function command.no_trim_empty()
		--: returns(OfGitInterpretTrailers)
		return made({ "--no-trim-empty" }, {})
	end
	function command.trailer(value)
		--: is(value, String)
		--: returns(OfGitInterpretTrailers)
		return made({ "--trailer=" .. words.checked_text(value) }, {  })
	end
	function command.no_trailer()
		--: returns(OfGitInterpretTrailers)
		return made({ "--no-trailer" }, {})
	end
	function command.where(value)
		--: is(value, String)
		--: returns(OfGitInterpretTrailers)
		return made({ "--where=" .. words.checked_text(value) }, {  })
	end
	function command.no_where()
		--: returns(OfGitInterpretTrailers)
		return made({ "--no-where" }, {})
	end
	function command.if_exists(value)
		--: is(value, String)
		--: returns(OfGitInterpretTrailers)
		return made({ "--if-exists=" .. words.checked_text(value) }, {  })
	end
	function command.no_if_exists()
		--: returns(OfGitInterpretTrailers)
		return made({ "--no-if-exists" }, {})
	end
	function command.if_missing(value)
		--: is(value, String)
		--: returns(OfGitInterpretTrailers)
		return made({ "--if-missing=" .. words.checked_text(value) }, {  })
	end
	function command.no_if_missing()
		--: returns(OfGitInterpretTrailers)
		return made({ "--no-if-missing" }, {})
	end
	function command.only_trailers()
		--: returns(OfGitInterpretTrailers)
		return made({ "--only-trailers" }, {})
	end
	function command.no_only_trailers()
		--: returns(OfGitInterpretTrailers)
		return made({ "--no-only-trailers" }, {})
	end
	function command.only_input()
		--: returns(OfGitInterpretTrailers)
		return made({ "--only-input" }, {})
	end
	function command.no_only_input()
		--: returns(OfGitInterpretTrailers)
		return made({ "--no-only-input" }, {})
	end
	function command.unfold()
		--: returns(OfGitInterpretTrailers)
		return made({ "--unfold" }, {})
	end
	function command.no_unfold()
		--: returns(OfGitInterpretTrailers)
		return made({ "--no-unfold" }, {})
	end
	function command.parse()
		--: returns(OfGitInterpretTrailers)
		return made({ "--parse" }, {})
	end
	function command.divider()
		--: returns(OfGitInterpretTrailers)
		return made({ "--divider" }, {})
	end
	function command.no_divider()
		--: returns(OfGitInterpretTrailers)
		return made({ "--no-divider" }, {})
	end
	M.interpret_trailers = command
end

--: OfGitLastModified = { is = "git last-modified", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitLastModified, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitLastModified)
		return { is = "git last-modified", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitLastModified))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "last-modified" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitLastModified)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitLastModified)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitLastModified)
		return made({ words.checked_text(value) }, {})
	end
	function command.recursive()
		--: returns(OfGitLastModified)
		return made({ "--recursive" }, {})
	end
	function command.show_trees()
		--: returns(OfGitLastModified)
		return made({ "--show-trees" }, {})
	end
	function command.recursive_()
		--: returns(OfGitLastModified)
		return made({ "--recursive" }, {})
	end
	function command.show_trees_()
		--: returns(OfGitLastModified)
		return made({ "--show-trees" }, {})
	end
	function command.max_depth(value)
		--: is(value, String)
		--: returns(OfGitLastModified)
		return made({ "--max-depth=" .. words.checked_text(value) }, {  })
	end
	function command.z()
		--: returns(OfGitLastModified)
		return made({ "-z" }, {})
	end
	M.last_modified = command
end

--: OfGitLog = { is = "git log", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitLog)
		return { is = "git log", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitLog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "log" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitLog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ words.checked_text(value) }, {})
	end
	function command.follow()
		--: returns(OfGitLog)
		return made({ "--follow" }, {})
	end
	function command.no_decorate()
		--: returns(OfGitLog)
		return made({ "--no-decorate" }, {})
	end
	function command.decorate(value)
		--: is(value, Optional(OneOf("short", "full", "auto", "no")))
		--: returns(OfGitLog)
		if value then return made({ "--decorate=" .. value }, {  }) end return made({ "--decorate" }, {})
	end
	function command.decorate_refs(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--decorate-refs=" .. words.checked_text(value) }, {  })
	end
	function command.decorate_refs_exclude(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--decorate-refs-exclude=" .. words.checked_text(value) }, {  })
	end
	function command.clear_decorations()
		--: returns(OfGitLog)
		return made({ "--clear-decorations" }, {})
	end
	function command.source()
		--: returns(OfGitLog)
		return made({ "--source" }, {})
	end
	function command.mailmap()
		--: returns(OfGitLog)
		return made({ "--mailmap" }, {})
	end
	function command.no_mailmap()
		--: returns(OfGitLog)
		return made({ "--no-mailmap" }, {})
	end
	function command.use_mailmap()
		--: returns(OfGitLog)
		return made({ "--use-mailmap" }, {})
	end
	function command.no_use_mailmap()
		--: returns(OfGitLog)
		return made({ "--no-use-mailmap" }, {})
	end
	function command.full_diff()
		--: returns(OfGitLog)
		return made({ "--full-diff" }, {})
	end
	function command.log_size()
		--: returns(OfGitLog)
		return made({ "--log-size" }, {})
	end
	function command.L(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "-L" .. words.checked_text(value) }, {  })
	end
	function command.L_(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "-L" .. words.checked_text(value) }, {  })
	end
	function command.max_count(value)
		--: is(value, Number)
		--: returns(OfGitLog)
		return made({ "--max-count=" .. words.text_from_number(value) }, {  })
	end
	function command.max_count_oldest(value)
		--: is(value, Number)
		--: returns(OfGitLog)
		return made({ "--max-count-oldest=" .. words.text_from_number(value) }, {  })
	end
	function command.skip(value)
		--: is(value, Number)
		--: returns(OfGitLog)
		return made({ "--skip=" .. words.text_from_number(value) }, {  })
	end
	function command.since(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--since=" .. words.checked_text(value) }, {  })
	end
	function command.after(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--after=" .. words.checked_text(value) }, {  })
	end
	function command.since_as_filter(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--since-as-filter=" .. words.checked_text(value) }, {  })
	end
	function command.until_(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--until=" .. words.checked_text(value) }, {  })
	end
	function command.before(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--before=" .. words.checked_text(value) }, {  })
	end
	function command.author(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--author=" .. words.checked_text(value) }, {  })
	end
	function command.committer(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--committer=" .. words.checked_text(value) }, {  })
	end
	function command.grep_reflog(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--grep-reflog=" .. words.checked_text(value) }, {  })
	end
	function command.grep(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--grep=" .. words.checked_text(value) }, {  })
	end
	function command.all_match()
		--: returns(OfGitLog)
		return made({ "--all-match" }, {})
	end
	function command.invert_grep()
		--: returns(OfGitLog)
		return made({ "--invert-grep" }, {})
	end
	function command.regexp_ignore_case()
		--: returns(OfGitLog)
		return made({ "--regexp-ignore-case" }, {})
	end
	function command.basic_regexp()
		--: returns(OfGitLog)
		return made({ "--basic-regexp" }, {})
	end
	function command.extended_regexp()
		--: returns(OfGitLog)
		return made({ "--extended-regexp" }, {})
	end
	function command.fixed_strings()
		--: returns(OfGitLog)
		return made({ "--fixed-strings" }, {})
	end
	function command.perl_regexp()
		--: returns(OfGitLog)
		return made({ "--perl-regexp" }, {})
	end
	function command.remove_empty()
		--: returns(OfGitLog)
		return made({ "--remove-empty" }, {})
	end
	function command.merges()
		--: returns(OfGitLog)
		return made({ "--merges" }, {})
	end
	function command.no_merges()
		--: returns(OfGitLog)
		return made({ "--no-merges" }, {})
	end
	function command.min_parents(value)
		--: is(value, Number)
		--: returns(OfGitLog)
		return made({ "--min-parents=" .. words.text_from_number(value) }, {  })
	end
	function command.max_parents(value)
		--: is(value, Number)
		--: returns(OfGitLog)
		return made({ "--max-parents=" .. words.text_from_number(value) }, {  })
	end
	function command.no_min_parents()
		--: returns(OfGitLog)
		return made({ "--no-min-parents" }, {})
	end
	function command.no_max_parents()
		--: returns(OfGitLog)
		return made({ "--no-max-parents" }, {})
	end
	function command.first_parent()
		--: returns(OfGitLog)
		return made({ "--first-parent" }, {})
	end
	function command.exclude_first_parent_only()
		--: returns(OfGitLog)
		return made({ "--exclude-first-parent-only" }, {})
	end
	function command.maximal_only()
		--: returns(OfGitLog)
		return made({ "--maximal-only" }, {})
	end
	function command.not_()
		--: returns(OfGitLog)
		return made({ "--not" }, {})
	end
	function command.all()
		--: returns(OfGitLog)
		return made({ "--all" }, {})
	end
	function command.branches(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--branches=" .. words.checked_text(value) }, {  }) end return made({ "--branches" }, {})
	end
	function command.tags(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--tags=" .. words.checked_text(value) }, {  }) end return made({ "--tags" }, {})
	end
	function command.remotes(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--remotes=" .. words.checked_text(value) }, {  }) end return made({ "--remotes" }, {})
	end
	function command.glob(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--glob=" .. words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--exclude=" .. words.checked_text(value) }, {  })
	end
	function command.exclude_hidden(value)
		--: is(value, OneOf("fetch", "receive", "uploadpack"))
		--: returns(OfGitLog)
		return made({ "--exclude-hidden=" .. value }, {  })
	end
	function command.reflog()
		--: returns(OfGitLog)
		return made({ "--reflog" }, {})
	end
	function command.alternate_refs()
		--: returns(OfGitLog)
		return made({ "--alternate-refs" }, {})
	end
	function command.single_worktree()
		--: returns(OfGitLog)
		return made({ "--single-worktree" }, {})
	end
	function command.ignore_missing()
		--: returns(OfGitLog)
		return made({ "--ignore-missing" }, {})
	end
	function command.bisect()
		--: returns(OfGitLog)
		return made({ "--bisect" }, {})
	end
	function command.stdin()
		--: returns(OfGitLog)
		return made({ "--stdin" }, {})
	end
	function command.cherry_mark()
		--: returns(OfGitLog)
		return made({ "--cherry-mark" }, {})
	end
	function command.cherry_pick()
		--: returns(OfGitLog)
		return made({ "--cherry-pick" }, {})
	end
	function command.left_only()
		--: returns(OfGitLog)
		return made({ "--left-only" }, {})
	end
	function command.right_only()
		--: returns(OfGitLog)
		return made({ "--right-only" }, {})
	end
	function command.cherry()
		--: returns(OfGitLog)
		return made({ "--cherry" }, {})
	end
	function command.walk_reflogs()
		--: returns(OfGitLog)
		return made({ "--walk-reflogs" }, {})
	end
	function command.merge()
		--: returns(OfGitLog)
		return made({ "--merge" }, {})
	end
	function command.boundary()
		--: returns(OfGitLog)
		return made({ "--boundary" }, {})
	end
	function command.simplify_by_decoration()
		--: returns(OfGitLog)
		return made({ "--simplify-by-decoration" }, {})
	end
	function command.show_pulls()
		--: returns(OfGitLog)
		return made({ "--show-pulls" }, {})
	end
	function command.full_history()
		--: returns(OfGitLog)
		return made({ "--full-history" }, {})
	end
	function command.dense()
		--: returns(OfGitLog)
		return made({ "--dense" }, {})
	end
	function command.sparse()
		--: returns(OfGitLog)
		return made({ "--sparse" }, {})
	end
	function command.simplify_merges()
		--: returns(OfGitLog)
		return made({ "--simplify-merges" }, {})
	end
	function command.ancestry_path(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--ancestry-path=" .. words.checked_text(value) }, {  }) end return made({ "--ancestry-path" }, {})
	end
	function command.date_order()
		--: returns(OfGitLog)
		return made({ "--date-order" }, {})
	end
	function command.author_date_order()
		--: returns(OfGitLog)
		return made({ "--author-date-order" }, {})
	end
	function command.topo_order()
		--: returns(OfGitLog)
		return made({ "--topo-order" }, {})
	end
	function command.reverse()
		--: returns(OfGitLog)
		return made({ "--reverse" }, {})
	end
	function command.no_walk(value)
		--: is(value, Optional(OneOf("sorted", "unsorted")))
		--: returns(OfGitLog)
		if value then return made({ "--no-walk=" .. value }, {  }) end return made({ "--no-walk" }, {})
	end
	function command.do_walk()
		--: returns(OfGitLog)
		return made({ "--do-walk" }, {})
	end
	function command.pretty(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--pretty=" .. words.checked_text(value) }, {  }) end return made({ "--pretty" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command.abbrev_commit()
		--: returns(OfGitLog)
		return made({ "--abbrev-commit" }, {})
	end
	function command.no_abbrev_commit()
		--: returns(OfGitLog)
		return made({ "--no-abbrev-commit" }, {})
	end
	function command.oneline()
		--: returns(OfGitLog)
		return made({ "--oneline" }, {})
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--encoding=" .. words.checked_text(value) }, {  })
	end
	function command.expand_tabs(value)
		--: is(value, Number)
		--: returns(OfGitLog)
		return made({ "--expand-tabs=" .. words.text_from_number(value) }, {  })
	end
	function command.expand_tabs_()
		--: returns(OfGitLog)
		return made({ "--expand-tabs" }, {})
	end
	function command.no_expand_tabs()
		--: returns(OfGitLog)
		return made({ "--no-expand-tabs" }, {})
	end
	function command.notes(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--notes=" .. words.checked_text(value) }, {  }) end return made({ "--notes" }, {})
	end
	function command.no_notes()
		--: returns(OfGitLog)
		return made({ "--no-notes" }, {})
	end
	function command.show_notes_by_default()
		--: returns(OfGitLog)
		return made({ "--show-notes-by-default" }, {})
	end
	function command.show_notes(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--show-notes=" .. words.checked_text(value) }, {  }) end return made({ "--show-notes" }, {})
	end
	function command.standard_notes()
		--: returns(OfGitLog)
		return made({ "--standard-notes" }, {})
	end
	function command.no_standard_notes()
		--: returns(OfGitLog)
		return made({ "--no-standard-notes" }, {})
	end
	function command.show_signature()
		--: returns(OfGitLog)
		return made({ "--show-signature" }, {})
	end
	function command.relative_date()
		--: returns(OfGitLog)
		return made({ "--relative-date" }, {})
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--date=" .. words.checked_text(value) }, {  })
	end
	function command.parents()
		--: returns(OfGitLog)
		return made({ "--parents" }, {})
	end
	function command.children()
		--: returns(OfGitLog)
		return made({ "--children" }, {})
	end
	function command.left_right()
		--: returns(OfGitLog)
		return made({ "--left-right" }, {})
	end
	function command.graph()
		--: returns(OfGitLog)
		return made({ "--graph" }, {})
	end
	function command.show_linear_break(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--show-linear-break=" .. words.checked_text(value) }, {  }) end return made({ "--show-linear-break" }, {})
	end
	function command.graph_lane_limit(value)
		--: is(value, Number)
		--: returns(OfGitLog)
		return made({ "--graph-lane-limit=" .. words.text_from_number(value) }, {  })
	end
	function command.no_graph_indent()
		--: returns(OfGitLog)
		return made({ "--no-graph-indent" }, {})
	end
	function command.graph_indent()
		--: returns(OfGitLog)
		return made({ "--graph-indent" }, {})
	end
	function command.patch()
		--: returns(OfGitLog)
		return made({ "--patch" }, {})
	end
	function command.no_patch()
		--: returns(OfGitLog)
		return made({ "--no-patch" }, {})
	end
	function command.m()
		--: returns(OfGitLog)
		return made({ "-m" }, {})
	end
	function command.c()
		--: returns(OfGitLog)
		return made({ "-c" }, {})
	end
	function command.cc()
		--: returns(OfGitLog)
		return made({ "--cc" }, {})
	end
	function command.dd()
		--: returns(OfGitLog)
		return made({ "--dd" }, {})
	end
	function command.remerge_diff()
		--: returns(OfGitLog)
		return made({ "--remerge-diff" }, {})
	end
	function command.no_diff_merges()
		--: returns(OfGitLog)
		return made({ "--no-diff-merges" }, {})
	end
	function command.diff_merges(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--diff-merges=" .. words.checked_text(value) }, {  })
	end
	function command.combined_all_paths()
		--: returns(OfGitLog)
		return made({ "--combined-all-paths" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfGitLog)
		return made({ "--unified=" .. words.text_from_number(value) }, {  })
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfGitLog)
		return made({ "--output=" .. value.path }, { value })
	end
	function command.output_indicator_new(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--output-indicator-new=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_old(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--output-indicator-old=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_context(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--output-indicator-context=" .. words.checked_text(value) }, {  })
	end
	function command.raw_()
		--: returns(OfGitLog)
		return made({ "--raw" }, {})
	end
	function command.patch_with_raw()
		--: returns(OfGitLog)
		return made({ "--patch-with-raw" }, {})
	end
	function command.t()
		--: returns(OfGitLog)
		return made({ "-t" }, {})
	end
	function command.indent_heuristic()
		--: returns(OfGitLog)
		return made({ "--indent-heuristic" }, {})
	end
	function command.no_indent_heuristic()
		--: returns(OfGitLog)
		return made({ "--no-indent-heuristic" }, {})
	end
	function command.minimal()
		--: returns(OfGitLog)
		return made({ "--minimal" }, {})
	end
	function command.patience()
		--: returns(OfGitLog)
		return made({ "--patience" }, {})
	end
	function command.histogram()
		--: returns(OfGitLog)
		return made({ "--histogram" }, {})
	end
	function command.anchored(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--anchored=" .. words.checked_text(value) }, {  })
	end
	function command.diff_algorithm(value)
		--: is(value, OneOf("patience", "minimal", "histogram", "myers"))
		--: returns(OfGitLog)
		return made({ "--diff-algorithm=" .. value }, {  })
	end
	function command.stat(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--stat=" .. words.checked_text(value) }, {  }) end return made({ "--stat" }, {})
	end
	function command.compact_summary()
		--: returns(OfGitLog)
		return made({ "--compact-summary" }, {})
	end
	function command.numstat()
		--: returns(OfGitLog)
		return made({ "--numstat" }, {})
	end
	function command.shortstat()
		--: returns(OfGitLog)
		return made({ "--shortstat" }, {})
	end
	function command.dirstat(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--dirstat=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat" }, {})
	end
	function command.cumulative()
		--: returns(OfGitLog)
		return made({ "--cumulative" }, {})
	end
	function command.dirstat_by_file(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--dirstat-by-file=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat-by-file" }, {})
	end
	function command.summary()
		--: returns(OfGitLog)
		return made({ "--summary" }, {})
	end
	function command.patch_with_stat()
		--: returns(OfGitLog)
		return made({ "--patch-with-stat" }, {})
	end
	function command.z()
		--: returns(OfGitLog)
		return made({ "-z" }, {})
	end
	function command.name_only()
		--: returns(OfGitLog)
		return made({ "--name-only" }, {})
	end
	function command.name_status()
		--: returns(OfGitLog)
		return made({ "--name-status" }, {})
	end
	function command.submodule(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--submodule=" .. words.checked_text(value) }, {  }) end return made({ "--submodule" }, {})
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--color=" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.no_color()
		--: returns(OfGitLog)
		return made({ "--no-color" }, {})
	end
	function command.color_moved(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--color-moved=" .. words.checked_text(value) }, {  }) end return made({ "--color-moved" }, {})
	end
	function command.no_color_moved()
		--: returns(OfGitLog)
		return made({ "--no-color-moved" }, {})
	end
	function command.color_moved_ws(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--color-moved-ws=" .. words.checked_text(value) }, {  })
	end
	function command.no_color_moved_ws()
		--: returns(OfGitLog)
		return made({ "--no-color-moved-ws" }, {})
	end
	function command.word_diff(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--word-diff=" .. words.checked_text(value) }, {  }) end return made({ "--word-diff" }, {})
	end
	function command.word_diff_regex(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--word-diff-regex=" .. words.checked_text(value) }, {  })
	end
	function command.color_words(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--color-words=" .. words.checked_text(value) }, {  }) end return made({ "--color-words" }, {})
	end
	function command.no_renames()
		--: returns(OfGitLog)
		return made({ "--no-renames" }, {})
	end
	function command.rename_empty()
		--: returns(OfGitLog)
		return made({ "--rename-empty" }, {})
	end
	function command.no_rename_empty()
		--: returns(OfGitLog)
		return made({ "--no-rename-empty" }, {})
	end
	function command.check()
		--: returns(OfGitLog)
		return made({ "--check" }, {})
	end
	function command.ws_error_highlight(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--ws-error-highlight=" .. words.checked_text(value) }, {  })
	end
	function command.full_index()
		--: returns(OfGitLog)
		return made({ "--full-index" }, {})
	end
	function command.binary()
		--: returns(OfGitLog)
		return made({ "--binary" }, {})
	end
	function command.abbrev(value)
		--: is(value, Optional(Number))
		--: returns(OfGitLog)
		if value then return made({ "--abbrev=" .. words.text_from_number(value) }, {  }) end return made({ "--abbrev" }, {})
	end
	function command.break_rewrites(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--break-rewrites=" .. words.checked_text(value) }, {  }) end return made({ "--break-rewrites" }, {})
	end
	function command.find_renames(value)
		--: is(value, Optional(Number))
		--: returns(OfGitLog)
		if value then return made({ "--find-renames=" .. words.text_from_number(value) }, {  }) end return made({ "--find-renames" }, {})
	end
	function command.find_copies(value)
		--: is(value, Optional(Number))
		--: returns(OfGitLog)
		if value then return made({ "--find-copies=" .. words.text_from_number(value) }, {  }) end return made({ "--find-copies" }, {})
	end
	function command.find_copies_harder()
		--: returns(OfGitLog)
		return made({ "--find-copies-harder" }, {})
	end
	function command.irreversible_delete()
		--: returns(OfGitLog)
		return made({ "--irreversible-delete" }, {})
	end
	function command.l(value)
		--: is(value, Number)
		--: returns(OfGitLog)
		return made({ "-l" .. words.text_from_number(value) }, {  })
	end
	function command.diff_filter(value)
		--: is(value, Optional(String))
		--: returns(OfGitLog)
		if value then return made({ "--diff-filter=" .. words.checked_text(value) }, {  }) end return made({ "--diff-filter" }, {})
	end
	function command.S(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "-S" .. words.checked_text(value) }, {  })
	end
	function command.G(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "-G" .. words.checked_text(value) }, {  })
	end
	function command.find_object(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--find-object=" .. words.checked_text(value) }, {  })
	end
	function command.pickaxe_all()
		--: returns(OfGitLog)
		return made({ "--pickaxe-all" }, {})
	end
	function command.pickaxe_regex()
		--: returns(OfGitLog)
		return made({ "--pickaxe-regex" }, {})
	end
	function command.O(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "-O" .. words.checked_text(value) }, {  })
	end
	function command.skip_to(value)
		--: is(value, Place)
		--: returns(OfGitLog)
		return made({ "--skip-to=" .. value.path }, { value })
	end
	function command.rotate_to(value)
		--: is(value, Place)
		--: returns(OfGitLog)
		return made({ "--rotate-to=" .. value.path }, { value })
	end
	function command.R()
		--: returns(OfGitLog)
		return made({ "-R" }, {})
	end
	function command.relative(value)
		--: is(value, Optional(Place))
		--: returns(OfGitLog)
		if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {})
	end
	function command.no_relative()
		--: returns(OfGitLog)
		return made({ "--no-relative" }, {})
	end
	function command.text_()
		--: returns(OfGitLog)
		return made({ "--text" }, {})
	end
	function command.ignore_cr_at_eol()
		--: returns(OfGitLog)
		return made({ "--ignore-cr-at-eol" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfGitLog)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfGitLog)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfGitLog)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfGitLog)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_matching_lines(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--ignore-matching-lines=" .. words.checked_text(value) }, {  })
	end
	function command.inter_hunk_context(value)
		--: is(value, Number)
		--: returns(OfGitLog)
		return made({ "--inter-hunk-context=" .. words.text_from_number(value) }, {  })
	end
	function command.function_context()
		--: returns(OfGitLog)
		return made({ "--function-context" }, {})
	end
	function command.ext_diff()
		--: returns(OfGitLog)
		return made({ "--ext-diff" }, {})
	end
	function command.no_ext_diff()
		--: returns(OfGitLog)
		return made({ "--no-ext-diff" }, {})
	end
	function command.textconv()
		--: returns(OfGitLog)
		return made({ "--textconv" }, {})
	end
	function command.no_textconv()
		--: returns(OfGitLog)
		return made({ "--no-textconv" }, {})
	end
	function command.ignore_submodules(value)
		--: is(value, Optional(OneOf("none", "untracked", "dirty", "all")))
		--: returns(OfGitLog)
		if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {})
	end
	function command.src_prefix(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--src-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.dst_prefix(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--dst-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.no_prefix()
		--: returns(OfGitLog)
		return made({ "--no-prefix" }, {})
	end
	function command.default_prefix()
		--: returns(OfGitLog)
		return made({ "--default-prefix" }, {})
	end
	function command.line_prefix(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--line-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.ita_invisible_in_index()
		--: returns(OfGitLog)
		return made({ "--ita-invisible-in-index" }, {})
	end
	function command.max_depth(value)
		--: is(value, String)
		--: returns(OfGitLog)
		return made({ "--max-depth=" .. words.checked_text(value) }, {  })
	end
	M.log = command
end

--: OfGitLsFiles = { is = "git ls-files", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitLsFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitLsFiles)
		return { is = "git ls-files", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitLsFiles))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "ls-files" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitLsFiles)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitLsFiles)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitLsFiles)
		return made({ words.checked_text(value) }, {})
	end
	function command.cached()
		--: returns(OfGitLsFiles)
		return made({ "--cached" }, {})
	end
	function command.deleted()
		--: returns(OfGitLsFiles)
		return made({ "--deleted" }, {})
	end
	function command.modified()
		--: returns(OfGitLsFiles)
		return made({ "--modified" }, {})
	end
	function command.others()
		--: returns(OfGitLsFiles)
		return made({ "--others" }, {})
	end
	function command.ignored()
		--: returns(OfGitLsFiles)
		return made({ "--ignored" }, {})
	end
	function command.stage()
		--: returns(OfGitLsFiles)
		return made({ "--stage" }, {})
	end
	function command.directory()
		--: returns(OfGitLsFiles)
		return made({ "--directory" }, {})
	end
	function command.no_empty_directory()
		--: returns(OfGitLsFiles)
		return made({ "--no-empty-directory" }, {})
	end
	function command.unmerged()
		--: returns(OfGitLsFiles)
		return made({ "--unmerged" }, {})
	end
	function command.killed()
		--: returns(OfGitLsFiles)
		return made({ "--killed" }, {})
	end
	function command.resolve_undo()
		--: returns(OfGitLsFiles)
		return made({ "--resolve-undo" }, {})
	end
	function command.z()
		--: returns(OfGitLsFiles)
		return made({ "-z" }, {})
	end
	function command.deduplicate()
		--: returns(OfGitLsFiles)
		return made({ "--deduplicate" }, {})
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfGitLsFiles)
		return made({ "--exclude=" .. words.checked_text(value) }, {  })
	end
	function command.exclude_from(value)
		--: is(value, Place)
		--: returns(OfGitLsFiles)
		return made({ "--exclude-from=" .. value.path }, { value })
	end
	function command.exclude_per_directory(value)
		--: is(value, Place)
		--: returns(OfGitLsFiles)
		return made({ "--exclude-per-directory=" .. value.path }, { value })
	end
	function command.exclude_standard()
		--: returns(OfGitLsFiles)
		return made({ "--exclude-standard" }, {})
	end
	function command.error_unmatch()
		--: returns(OfGitLsFiles)
		return made({ "--error-unmatch" }, {})
	end
	function command.with_tree(value)
		--: is(value, String)
		--: returns(OfGitLsFiles)
		return made({ "--with-tree=" .. words.checked_text(value) }, {  })
	end
	function command.t()
		--: returns(OfGitLsFiles)
		return made({ "-t" }, {})
	end
	function command.v()
		--: returns(OfGitLsFiles)
		return made({ "-v" }, {})
	end
	function command.f()
		--: returns(OfGitLsFiles)
		return made({ "-f" }, {})
	end
	function command.full_name()
		--: returns(OfGitLsFiles)
		return made({ "--full-name" }, {})
	end
	function command.recurse_submodules()
		--: returns(OfGitLsFiles)
		return made({ "--recurse-submodules" }, {})
	end
	function command.abbrev(value)
		--: is(value, Optional(Number))
		--: returns(OfGitLsFiles)
		if value then return made({ "--abbrev=" .. words.text_from_number(value) }, {  }) end return made({ "--abbrev" }, {})
	end
	function command.debug()
		--: returns(OfGitLsFiles)
		return made({ "--debug" }, {})
	end
	function command.eol()
		--: returns(OfGitLsFiles)
		return made({ "--eol" }, {})
	end
	function command.sparse()
		--: returns(OfGitLsFiles)
		return made({ "--sparse" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfGitLsFiles)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	M.ls_files = command
end

--: OfGitLsFilesLsFiles = { is = "git ls-files ls-files", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitLsFilesLsFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitLsFilesLsFiles)
		return { is = "git ls-files ls-files", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitLsFilesLsFiles))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "ls-files", "ls-files" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitLsFilesLsFiles)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitLsFilesLsFiles)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitLsFilesLsFiles)
		return made({ words.checked_text(value) }, {})
	end
	function command.stage()
		--: returns(OfGitLsFilesLsFiles)
		return made({ "--stage" }, {})
	end
	M.ls_files_ls_files = command
end

--: OfGitLsRemote = { is = "git ls-remote", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitLsRemote, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitLsRemote)
		return { is = "git ls-remote", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitLsRemote))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "ls-remote" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitLsRemote)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitLsRemote)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitLsRemote)
		return made({ words.checked_text(value) }, {})
	end
	function command.branches()
		--: returns(OfGitLsRemote)
		return made({ "--branches" }, {})
	end
	function command.tags()
		--: returns(OfGitLsRemote)
		return made({ "--tags" }, {})
	end
	function command.branches_()
		--: returns(OfGitLsRemote)
		return made({ "--branches" }, {})
	end
	function command.tags_()
		--: returns(OfGitLsRemote)
		return made({ "--tags" }, {})
	end
	function command.refs()
		--: returns(OfGitLsRemote)
		return made({ "--refs" }, {})
	end
	function command.quiet()
		--: returns(OfGitLsRemote)
		return made({ "--quiet" }, {})
	end
	function command.upload_pack(value)
		--: is(value, String)
		--: returns(OfGitLsRemote)
		return made({ "--upload-pack=" .. words.checked_text(value) }, {  })
	end
	function command.exit_code()
		--: returns(OfGitLsRemote)
		return made({ "--exit-code" }, {})
	end
	function command.get_url()
		--: returns(OfGitLsRemote)
		return made({ "--get-url" }, {})
	end
	function command.symref()
		--: returns(OfGitLsRemote)
		return made({ "--symref" }, {})
	end
	function command.sort(value)
		--: is(value, String)
		--: returns(OfGitLsRemote)
		return made({ "--sort=" .. words.checked_text(value) }, {  })
	end
	function command.server_option(value)
		--: is(value, String)
		--: returns(OfGitLsRemote)
		return made({ "--server-option=" .. words.checked_text(value) }, {  })
	end
	M.ls_remote = command
end

--: OfGitLsTree = { is = "git ls-tree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitLsTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitLsTree)
		return { is = "git ls-tree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitLsTree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "ls-tree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitLsTree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitLsTree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitLsTree)
		return made({ words.checked_text(value) }, {})
	end
	function command.d()
		--: returns(OfGitLsTree)
		return made({ "-d" }, {})
	end
	function command.r()
		--: returns(OfGitLsTree)
		return made({ "-r" }, {})
	end
	function command.t()
		--: returns(OfGitLsTree)
		return made({ "-t" }, {})
	end
	function command.long()
		--: returns(OfGitLsTree)
		return made({ "--long" }, {})
	end
	function command.z()
		--: returns(OfGitLsTree)
		return made({ "-z" }, {})
	end
	function command.name_only()
		--: returns(OfGitLsTree)
		return made({ "--name-only" }, {})
	end
	function command.name_status()
		--: returns(OfGitLsTree)
		return made({ "--name-status" }, {})
	end
	function command.object_only()
		--: returns(OfGitLsTree)
		return made({ "--object-only" }, {})
	end
	function command.abbrev(value)
		--: is(value, Optional(Number))
		--: returns(OfGitLsTree)
		if value then return made({ "--abbrev=" .. words.text_from_number(value) }, {  }) end return made({ "--abbrev" }, {})
	end
	function command.full_name()
		--: returns(OfGitLsTree)
		return made({ "--full-name" }, {})
	end
	function command.full_tree()
		--: returns(OfGitLsTree)
		return made({ "--full-tree" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfGitLsTree)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	M.ls_tree = command
end

--: OfGitMailinfo = { is = "git mailinfo", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitMailinfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitMailinfo)
		return { is = "git mailinfo", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitMailinfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "mailinfo" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitMailinfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitMailinfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitMailinfo)
		return made({ words.checked_text(value) }, {})
	end
	function command.k()
		--: returns(OfGitMailinfo)
		return made({ "-k" }, {})
	end
	function command.b()
		--: returns(OfGitMailinfo)
		return made({ "-b" }, {})
	end
	function command.u()
		--: returns(OfGitMailinfo)
		return made({ "-u" }, {})
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfGitMailinfo)
		return made({ "--encoding=" .. words.checked_text(value) }, {  })
	end
	function command.n()
		--: returns(OfGitMailinfo)
		return made({ "-n" }, {})
	end
	function command.message_id()
		--: returns(OfGitMailinfo)
		return made({ "--message-id" }, {})
	end
	function command.scissors()
		--: returns(OfGitMailinfo)
		return made({ "--scissors" }, {})
	end
	function command.no_scissors()
		--: returns(OfGitMailinfo)
		return made({ "--no-scissors" }, {})
	end
	function command.quoted_cr(value)
		--: is(value, String)
		--: returns(OfGitMailinfo)
		return made({ "--quoted-cr=" .. words.checked_text(value) }, {  })
	end
	M.mailinfo = command
end

--: OfGitMailsplit = { is = "git mailsplit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitMailsplit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitMailsplit)
		return { is = "git mailsplit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitMailsplit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "mailsplit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitMailsplit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitMailsplit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitMailsplit)
		return made({ words.checked_text(value) }, {})
	end
	function command.o(value)
		--: is(value, Place)
		--: returns(OfGitMailsplit)
		return made({ "-o" .. value.path }, { value })
	end
	function command.b()
		--: returns(OfGitMailsplit)
		return made({ "-b" }, {})
	end
	function command.d(value)
		--: is(value, String)
		--: returns(OfGitMailsplit)
		return made({ "-d" .. words.checked_text(value) }, {  })
	end
	function command.f(value)
		--: is(value, String)
		--: returns(OfGitMailsplit)
		return made({ "-f" .. words.checked_text(value) }, {  })
	end
	function command.keep_cr()
		--: returns(OfGitMailsplit)
		return made({ "--keep-cr" }, {})
	end
	function command.mboxrd()
		--: returns(OfGitMailsplit)
		return made({ "--mboxrd" }, {})
	end
	M.mailsplit = command
end

--: OfGitMaintenance = { is = "git maintenance", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitMaintenance, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitMaintenance)
		return { is = "git maintenance", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitMaintenance))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "maintenance" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitMaintenance)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitMaintenance)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitMaintenance)
		return made({ words.checked_text(value) }, {})
	end
	function command.auto()
		--: returns(OfGitMaintenance)
		return made({ "--auto" }, {})
	end
	function command.schedule()
		--: returns(OfGitMaintenance)
		return made({ "--schedule" }, {})
	end
	function command.quiet()
		--: returns(OfGitMaintenance)
		return made({ "--quiet" }, {})
	end
	function command.task(value)
		--: is(value, String)
		--: returns(OfGitMaintenance)
		return made({ "--task=" .. words.checked_text(value) }, {  })
	end
	function command.scheduler(value)
		--: is(value, OneOf("auto", "crontab", "systemd-timer", "launchctl", "schtasks"))
		--: returns(OfGitMaintenance)
		return made({ "--scheduler=" .. value }, {  })
	end
	M.maintenance = command
end

--: OfGitMerge = { is = "git merge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitMerge)
		return { is = "git merge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitMerge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "merge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitMerge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitMerge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitMerge)
		return made({ words.checked_text(value) }, {})
	end
	function command.n()
		--: returns(OfGitMerge)
		return made({ "-n" }, {})
	end
	function command.no_commit()
		--: returns(OfGitMerge)
		return made({ "--no-commit" }, {})
	end
	function command.commit()
		--: returns(OfGitMerge)
		return made({ "--commit" }, {})
	end
	function command.no_commit_()
		--: returns(OfGitMerge)
		return made({ "--no-commit" }, {})
	end
	function command.edit()
		--: returns(OfGitMerge)
		return made({ "--edit" }, {})
	end
	function command.no_edit()
		--: returns(OfGitMerge)
		return made({ "--no-edit" }, {})
	end
	function command.cleanup(value)
		--: is(value, String)
		--: returns(OfGitMerge)
		return made({ "--cleanup=" .. words.checked_text(value) }, {  })
	end
	function command.ff()
		--: returns(OfGitMerge)
		return made({ "--ff" }, {})
	end
	function command.no_ff()
		--: returns(OfGitMerge)
		return made({ "--no-ff" }, {})
	end
	function command.ff_only()
		--: returns(OfGitMerge)
		return made({ "--ff-only" }, {})
	end
	function command.gpg_sign(value)
		--: is(value, Optional(String))
		--: returns(OfGitMerge)
		if value then return made({ "--gpg-sign=" .. words.checked_text(value) }, {  }) end return made({ "--gpg-sign" }, {})
	end
	function command.no_gpg_sign()
		--: returns(OfGitMerge)
		return made({ "--no-gpg-sign" }, {})
	end
	function command.log(value)
		--: is(value, Optional(Number))
		--: returns(OfGitMerge)
		if value then return made({ "--log=" .. words.text_from_number(value) }, {  }) end return made({ "--log" }, {})
	end
	function command.no_log()
		--: returns(OfGitMerge)
		return made({ "--no-log" }, {})
	end
	function command.signoff()
		--: returns(OfGitMerge)
		return made({ "--signoff" }, {})
	end
	function command.no_signoff()
		--: returns(OfGitMerge)
		return made({ "--no-signoff" }, {})
	end
	function command.stat()
		--: returns(OfGitMerge)
		return made({ "--stat" }, {})
	end
	function command.no_stat()
		--: returns(OfGitMerge)
		return made({ "--no-stat" }, {})
	end
	function command.compact_summary()
		--: returns(OfGitMerge)
		return made({ "--compact-summary" }, {})
	end
	function command.squash()
		--: returns(OfGitMerge)
		return made({ "--squash" }, {})
	end
	function command.no_squash()
		--: returns(OfGitMerge)
		return made({ "--no-squash" }, {})
	end
	function command.verify()
		--: returns(OfGitMerge)
		return made({ "--verify" }, {})
	end
	function command.no_verify()
		--: returns(OfGitMerge)
		return made({ "--no-verify" }, {})
	end
	function command.strategy(value)
		--: is(value, String)
		--: returns(OfGitMerge)
		return made({ "--strategy=" .. words.checked_text(value) }, {  })
	end
	function command.strategy_option(value)
		--: is(value, String)
		--: returns(OfGitMerge)
		return made({ "--strategy-option=" .. words.checked_text(value) }, {  })
	end
	function command.verify_signatures()
		--: returns(OfGitMerge)
		return made({ "--verify-signatures" }, {})
	end
	function command.no_verify_signatures()
		--: returns(OfGitMerge)
		return made({ "--no-verify-signatures" }, {})
	end
	function command.summary()
		--: returns(OfGitMerge)
		return made({ "--summary" }, {})
	end
	function command.no_summary()
		--: returns(OfGitMerge)
		return made({ "--no-summary" }, {})
	end
	function command.quiet()
		--: returns(OfGitMerge)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfGitMerge)
		return made({ "--verbose" }, {})
	end
	function command.progress()
		--: returns(OfGitMerge)
		return made({ "--progress" }, {})
	end
	function command.no_progress()
		--: returns(OfGitMerge)
		return made({ "--no-progress" }, {})
	end
	function command.autostash()
		--: returns(OfGitMerge)
		return made({ "--autostash" }, {})
	end
	function command.no_autostash()
		--: returns(OfGitMerge)
		return made({ "--no-autostash" }, {})
	end
	function command.allow_unrelated_histories()
		--: returns(OfGitMerge)
		return made({ "--allow-unrelated-histories" }, {})
	end
	function command.m(value)
		--: is(value, String)
		--: returns(OfGitMerge)
		return made({ "-m", words.checked_text(value) }, {  })
	end
	function command.into_name(value)
		--: is(value, String)
		--: returns(OfGitMerge)
		return made({ "--into-name", words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfGitMerge)
		return made({ "--file=" .. value.path }, { value })
	end
	function command.rerere_autoupdate()
		--: returns(OfGitMerge)
		return made({ "--rerere-autoupdate" }, {})
	end
	function command.no_rerere_autoupdate()
		--: returns(OfGitMerge)
		return made({ "--no-rerere-autoupdate" }, {})
	end
	function command.overwrite_ignore()
		--: returns(OfGitMerge)
		return made({ "--overwrite-ignore" }, {})
	end
	function command.no_overwrite_ignore()
		--: returns(OfGitMerge)
		return made({ "--no-overwrite-ignore" }, {})
	end
	function command.abort()
		--: returns(OfGitMerge)
		return made({ "--abort" }, {})
	end
	function command.quit()
		--: returns(OfGitMerge)
		return made({ "--quit" }, {})
	end
	function command.continue()
		--: returns(OfGitMerge)
		return made({ "--continue" }, {})
	end
	M.merge = command
end

--: OfGitMergeBase = { is = "git merge-base", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitMergeBase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitMergeBase)
		return { is = "git merge-base", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitMergeBase))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "merge-base" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitMergeBase)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitMergeBase)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitMergeBase)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfGitMergeBase)
		return made({ "--all" }, {})
	end
	function command.octopus()
		--: returns(OfGitMergeBase)
		return made({ "--octopus" }, {})
	end
	function command.independent()
		--: returns(OfGitMergeBase)
		return made({ "--independent" }, {})
	end
	function command.is_ancestor()
		--: returns(OfGitMergeBase)
		return made({ "--is-ancestor" }, {})
	end
	function command.fork_point()
		--: returns(OfGitMergeBase)
		return made({ "--fork-point" }, {})
	end
	function command.all_()
		--: returns(OfGitMergeBase)
		return made({ "--all" }, {})
	end
	M.merge_base = command
end

--: OfGitMergeFile = { is = "git merge-file", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitMergeFile, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitMergeFile)
		return { is = "git merge-file", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitMergeFile))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "merge-file" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitMergeFile)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitMergeFile)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitMergeFile)
		return made({ words.checked_text(value) }, {})
	end
	function command.object_id()
		--: returns(OfGitMergeFile)
		return made({ "--object-id" }, {})
	end
	function command.L(value)
		--: is(value, String)
		--: returns(OfGitMergeFile)
		return made({ "-L", words.checked_text(value) }, {  })
	end
	function command.p()
		--: returns(OfGitMergeFile)
		return made({ "-p" }, {})
	end
	function command.q()
		--: returns(OfGitMergeFile)
		return made({ "-q" }, {})
	end
	function command.diff3()
		--: returns(OfGitMergeFile)
		return made({ "--diff3" }, {})
	end
	function command.zdiff3()
		--: returns(OfGitMergeFile)
		return made({ "--zdiff3" }, {})
	end
	function command.ours()
		--: returns(OfGitMergeFile)
		return made({ "--ours" }, {})
	end
	function command.theirs()
		--: returns(OfGitMergeFile)
		return made({ "--theirs" }, {})
	end
	function command.union()
		--: returns(OfGitMergeFile)
		return made({ "--union" }, {})
	end
	function command.diff_algorithm(value)
		--: is(value, OneOf("patience", "minimal", "histogram", "myers"))
		--: returns(OfGitMergeFile)
		return made({ "--diff-algorithm=" .. value }, {  })
	end
	M.merge_file = command
end

--: OfGitMergeIndex = { is = "git merge-index", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitMergeIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitMergeIndex)
		return { is = "git merge-index", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitMergeIndex))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "merge-index" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitMergeIndex)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitMergeIndex)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitMergeIndex)
		return made({ words.checked_text(value) }, {})
	end
	function command.a()
		--: returns(OfGitMergeIndex)
		return made({ "-a" }, {})
	end
	function command.o()
		--: returns(OfGitMergeIndex)
		return made({ "-o" }, {})
	end
	function command.q()
		--: returns(OfGitMergeIndex)
		return made({ "-q" }, {})
	end
	M.merge_index = command
end

--: OfGitMergeOneFile = { is = "git merge-one-file", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitMergeOneFile, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitMergeOneFile)
		return { is = "git merge-one-file", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitMergeOneFile))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "merge-one-file" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitMergeOneFile)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitMergeOneFile)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitMergeOneFile)
		return made({ words.checked_text(value) }, {})
	end
	M.merge_one_file = command
end

--: OfGitMergeTree = { is = "git merge-tree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitMergeTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitMergeTree)
		return { is = "git merge-tree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitMergeTree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "merge-tree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitMergeTree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitMergeTree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitMergeTree)
		return made({ words.checked_text(value) }, {})
	end
	function command.write_tree()
		--: returns(OfGitMergeTree)
		return made({ "--write-tree" }, {})
	end
	function command.trivial_merge()
		--: returns(OfGitMergeTree)
		return made({ "--trivial-merge" }, {})
	end
	function command.stdin()
		--: returns(OfGitMergeTree)
		return made({ "--stdin" }, {})
	end
	function command.z()
		--: returns(OfGitMergeTree)
		return made({ "-z" }, {})
	end
	function command.name_only()
		--: returns(OfGitMergeTree)
		return made({ "--name-only" }, {})
	end
	function command.messages()
		--: returns(OfGitMergeTree)
		return made({ "--messages" }, {})
	end
	function command.no_messages()
		--: returns(OfGitMergeTree)
		return made({ "--no-messages" }, {})
	end
	function command.quiet()
		--: returns(OfGitMergeTree)
		return made({ "--quiet" }, {})
	end
	function command.allow_unrelated_histories()
		--: returns(OfGitMergeTree)
		return made({ "--allow-unrelated-histories" }, {})
	end
	function command.merge_base(value)
		--: is(value, String)
		--: returns(OfGitMergeTree)
		return made({ "--merge-base=" .. words.checked_text(value) }, {  })
	end
	function command.strategy_option(value)
		--: is(value, String)
		--: returns(OfGitMergeTree)
		return made({ "--strategy-option=" .. words.checked_text(value) }, {  })
	end
	M.merge_tree = command
end

--: OfGitMergeTreeMergeTree = { is = "git merge-tree merge-tree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitMergeTreeMergeTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitMergeTreeMergeTree)
		return { is = "git merge-tree merge-tree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitMergeTreeMergeTree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "merge-tree", "merge-tree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitMergeTreeMergeTree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitMergeTreeMergeTree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitMergeTreeMergeTree)
		return made({ words.checked_text(value) }, {})
	end
	function command.stdin()
		--: returns(OfGitMergeTreeMergeTree)
		return made({ "--stdin" }, {})
	end
	M.merge_tree_merge_tree = command
end

--: OfGitMergetool = { is = "git mergetool", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitMergetool, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitMergetool)
		return { is = "git mergetool", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitMergetool))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "mergetool" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitMergetool)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitMergetool)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitMergetool)
		return made({ words.checked_text(value) }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfGitMergetool)
		return made({ "--tool=" .. words.checked_text(value) }, {  })
	end
	function command.tool_(value)
		--: is(value, String)
		--: returns(OfGitMergetool)
		return made({ "--tool=" .. words.checked_text(value) }, {  })
	end
	function command.tool_help()
		--: returns(OfGitMergetool)
		return made({ "--tool-help" }, {})
	end
	function command.no_prompt()
		--: returns(OfGitMergetool)
		return made({ "--no-prompt" }, {})
	end
	function command.prompt()
		--: returns(OfGitMergetool)
		return made({ "--prompt" }, {})
	end
	function command.gui()
		--: returns(OfGitMergetool)
		return made({ "--gui" }, {})
	end
	function command.no_gui()
		--: returns(OfGitMergetool)
		return made({ "--no-gui" }, {})
	end
	function command.O(value)
		--: is(value, String)
		--: returns(OfGitMergetool)
		return made({ "-O" .. words.checked_text(value) }, {  })
	end
	M.mergetool = command
end

--: OfGitMktag = { is = "git mktag", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitMktag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitMktag)
		return { is = "git mktag", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitMktag))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "mktag" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitMktag)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitMktag)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitMktag)
		return made({ words.checked_text(value) }, {})
	end
	function command.strict()
		--: returns(OfGitMktag)
		return made({ "--strict" }, {})
	end
	M.mktag = command
end

--: OfGitMktree = { is = "git mktree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitMktree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitMktree)
		return { is = "git mktree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitMktree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "mktree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitMktree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitMktree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitMktree)
		return made({ words.checked_text(value) }, {})
	end
	function command.z()
		--: returns(OfGitMktree)
		return made({ "-z" }, {})
	end
	function command.missing()
		--: returns(OfGitMktree)
		return made({ "--missing" }, {})
	end
	function command.batch()
		--: returns(OfGitMktree)
		return made({ "--batch" }, {})
	end
	M.mktree = command
end

--: OfGitMultiPackIndex = { is = "git multi-pack-index", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitMultiPackIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitMultiPackIndex)
		return { is = "git multi-pack-index", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitMultiPackIndex))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "multi-pack-index" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitMultiPackIndex)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitMultiPackIndex)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitMultiPackIndex)
		return made({ words.checked_text(value) }, {})
	end
	function command.batch_size(value)
		--: is(value, String)
		--: returns(OfGitMultiPackIndex)
		return made({ "--batch-size=" .. words.checked_text(value) }, {  })
	end
	function command.object_dir(value)
		--: is(value, Place)
		--: returns(OfGitMultiPackIndex)
		return made({ "--object-dir=" .. value.path }, { value })
	end
	function command.progress()
		--: returns(OfGitMultiPackIndex)
		return made({ "--progress" }, {})
	end
	function command.no_progress()
		--: returns(OfGitMultiPackIndex)
		return made({ "--no-progress" }, {})
	end
	function command.preferred_pack(value)
		--: is(value, String)
		--: returns(OfGitMultiPackIndex)
		return made({ "--preferred-pack=" .. words.checked_text(value) }, {  })
	end
	function command.bitmap()
		--: returns(OfGitMultiPackIndex)
		return made({ "--bitmap" }, {})
	end
	function command.no_bitmap()
		--: returns(OfGitMultiPackIndex)
		return made({ "--no-bitmap" }, {})
	end
	function command.stdin_packs()
		--: returns(OfGitMultiPackIndex)
		return made({ "--stdin-packs" }, {})
	end
	function command.refs_snapshot(value)
		--: is(value, Place)
		--: returns(OfGitMultiPackIndex)
		return made({ "--refs-snapshot=" .. value.path }, { value })
	end
	function command.incremental()
		--: returns(OfGitMultiPackIndex)
		return made({ "--incremental" }, {})
	end
	function command.write_chain_file()
		--: returns(OfGitMultiPackIndex)
		return made({ "--write-chain-file" }, {})
	end
	function command.no_write_chain_file()
		--: returns(OfGitMultiPackIndex)
		return made({ "--no-write-chain-file" }, {})
	end
	function command.base(value)
		--: is(value, String)
		--: returns(OfGitMultiPackIndex)
		return made({ "--base=" .. words.checked_text(value) }, {  })
	end
	M.multi_pack_index = command
end

--: OfGitMv = { is = "git mv", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitMv, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitMv)
		return { is = "git mv", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitMv))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "mv" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitMv)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitMv)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitMv)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfGitMv)
		return made({ "--force" }, {})
	end
	function command.k()
		--: returns(OfGitMv)
		return made({ "-k" }, {})
	end
	function command.dry_run()
		--: returns(OfGitMv)
		return made({ "--dry-run" }, {})
	end
	function command.verbose()
		--: returns(OfGitMv)
		return made({ "--verbose" }, {})
	end
	M.mv = command
end

--: OfGitNameRev = { is = "git name-rev", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitNameRev, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitNameRev)
		return { is = "git name-rev", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitNameRev))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "name-rev" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitNameRev)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitNameRev)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitNameRev)
		return made({ words.checked_text(value) }, {})
	end
	function command.tags()
		--: returns(OfGitNameRev)
		return made({ "--tags" }, {})
	end
	function command.refs(value)
		--: is(value, String)
		--: returns(OfGitNameRev)
		return made({ "--refs=" .. words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfGitNameRev)
		return made({ "--exclude=" .. words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfGitNameRev)
		return made({ "--all" }, {})
	end
	function command.annotate_stdin()
		--: returns(OfGitNameRev)
		return made({ "--annotate-stdin" }, {})
	end
	function command.name_only()
		--: returns(OfGitNameRev)
		return made({ "--name-only" }, {})
	end
	function command.no_undefined()
		--: returns(OfGitNameRev)
		return made({ "--no-undefined" }, {})
	end
	function command.always()
		--: returns(OfGitNameRev)
		return made({ "--always" }, {})
	end
	M.name_rev = command
end

--: OfGitNotes = { is = "git notes", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitNotes, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitNotes)
		return { is = "git notes", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitNotes))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "notes" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitNotes)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitNotes)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitNotes)
		return made({ words.checked_text(value) }, {})
	end
	function command.e()
		--: returns(OfGitNotes)
		return made({ "-e" }, {})
	end
	function command.force()
		--: returns(OfGitNotes)
		return made({ "--force" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfGitNotes)
		return made({ "--message=" .. words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfGitNotes)
		return made({ "--file=" .. value.path }, { value })
	end
	function command.reuse_message(value)
		--: is(value, String)
		--: returns(OfGitNotes)
		return made({ "--reuse-message=" .. words.checked_text(value) }, {  })
	end
	function command.reedit_message(value)
		--: is(value, String)
		--: returns(OfGitNotes)
		return made({ "--reedit-message=" .. words.checked_text(value) }, {  })
	end
	function command.allow_empty()
		--: returns(OfGitNotes)
		return made({ "--allow-empty" }, {})
	end
	function command.separator(value)
		--: is(value, String)
		--: returns(OfGitNotes)
		return made({ "--separator=" .. words.checked_text(value) }, {  })
	end
	function command.separator_()
		--: returns(OfGitNotes)
		return made({ "--separator" }, {})
	end
	function command.no_separator()
		--: returns(OfGitNotes)
		return made({ "--no-separator" }, {})
	end
	function command.stripspace()
		--: returns(OfGitNotes)
		return made({ "--stripspace" }, {})
	end
	function command.no_stripspace()
		--: returns(OfGitNotes)
		return made({ "--no-stripspace" }, {})
	end
	function command.ref(value)
		--: is(value, String)
		--: returns(OfGitNotes)
		return made({ "--ref=" .. words.checked_text(value) }, {  })
	end
	function command.ignore_missing()
		--: returns(OfGitNotes)
		return made({ "--ignore-missing" }, {})
	end
	function command.stdin()
		--: returns(OfGitNotes)
		return made({ "--stdin" }, {})
	end
	function command.dry_run()
		--: returns(OfGitNotes)
		return made({ "--dry-run" }, {})
	end
	function command.strategy(value)
		--: is(value, String)
		--: returns(OfGitNotes)
		return made({ "--strategy=" .. words.checked_text(value) }, {  })
	end
	function command.commit()
		--: returns(OfGitNotes)
		return made({ "--commit" }, {})
	end
	function command.abort()
		--: returns(OfGitNotes)
		return made({ "--abort" }, {})
	end
	function command.quiet()
		--: returns(OfGitNotes)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfGitNotes)
		return made({ "--verbose" }, {})
	end
	M.notes = command
end

--: OfGitP4 = { is = "git p4", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitP4, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitP4)
		return { is = "git p4", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitP4))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "p4" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitP4)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitP4)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitP4)
		return made({ words.checked_text(value) }, {})
	end
	function command.git_dir(value)
		--: is(value, Place)
		--: returns(OfGitP4)
		return made({ "--git-dir", value.path }, { value })
	end
	function command.verbose()
		--: returns(OfGitP4)
		return made({ "--verbose" }, {})
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfGitP4)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.detect_branches()
		--: returns(OfGitP4)
		return made({ "--detect-branches" }, {})
	end
	function command.changesfile(value)
		--: is(value, Place)
		--: returns(OfGitP4)
		return made({ "--changesfile", value.path }, { value })
	end
	function command.silent()
		--: returns(OfGitP4)
		return made({ "--silent" }, {})
	end
	function command.detect_labels()
		--: returns(OfGitP4)
		return made({ "--detect-labels" }, {})
	end
	function command.import_labels()
		--: returns(OfGitP4)
		return made({ "--import-labels" }, {})
	end
	function command.import_local()
		--: returns(OfGitP4)
		return made({ "--import-local" }, {})
	end
	function command.max_changes(value)
		--: is(value, Number)
		--: returns(OfGitP4)
		return made({ "--max-changes", words.text_from_number(value) }, {  })
	end
	function command.changes_block_size(value)
		--: is(value, Number)
		--: returns(OfGitP4)
		return made({ "--changes-block-size", words.text_from_number(value) }, {  })
	end
	function command.keep_path()
		--: returns(OfGitP4)
		return made({ "--keep-path" }, {})
	end
	function command.use_client_spec()
		--: returns(OfGitP4)
		return made({ "--use-client-spec" }, {})
	end
	function command.destination(value)
		--: is(value, Place)
		--: returns(OfGitP4)
		return made({ "--destination", value.path }, { value })
	end
	function command.bare()
		--: returns(OfGitP4)
		return made({ "--bare" }, {})
	end
	function command.origin(value)
		--: is(value, String)
		--: returns(OfGitP4)
		return made({ "--origin", words.checked_text(value) }, {  })
	end
	function command.M()
		--: returns(OfGitP4)
		return made({ "-M" }, {})
	end
	function command.preserve_user()
		--: returns(OfGitP4)
		return made({ "--preserve-user" }, {})
	end
	function command.export_labels()
		--: returns(OfGitP4)
		return made({ "--export-labels" }, {})
	end
	function command.dry_run()
		--: returns(OfGitP4)
		return made({ "--dry-run" }, {})
	end
	function command.prepare_p4_only()
		--: returns(OfGitP4)
		return made({ "--prepare-p4-only" }, {})
	end
	function command.shelve()
		--: returns(OfGitP4)
		return made({ "--shelve" }, {})
	end
	function command.update_shelve(value)
		--: is(value, String)
		--: returns(OfGitP4)
		return made({ "--update-shelve", words.checked_text(value) }, {  })
	end
	function command.conflict(value)
		--: is(value, OneOf("ask", "skip", "quit"))
		--: returns(OfGitP4)
		return made({ "--conflict=" .. value }, {  })
	end
	function command.commit(value)
		--: is(value, String)
		--: returns(OfGitP4)
		return made({ "--commit", words.checked_text(value) }, {  })
	end
	function command.disable_rebase()
		--: returns(OfGitP4)
		return made({ "--disable-rebase" }, {})
	end
	function command.disable_p4sync()
		--: returns(OfGitP4)
		return made({ "--disable-p4sync" }, {})
	end
	M.p4 = command
end

--: OfGitP4Clone = { is = "git p4 clone", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitP4Clone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitP4Clone)
		return { is = "git p4 clone", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitP4Clone))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "p4", "clone" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitP4Clone)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitP4Clone)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitP4Clone)
		return made({ words.checked_text(value) }, {})
	end
	M.p4_clone = command
end

--: OfGitP4Rebase = { is = "git p4 rebase", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitP4Rebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitP4Rebase)
		return { is = "git p4 rebase", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitP4Rebase))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "p4", "rebase" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitP4Rebase)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitP4Rebase)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitP4Rebase)
		return made({ words.checked_text(value) }, {})
	end
	M.p4_rebase = command
end

--: OfGitP4Submit = { is = "git p4 submit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitP4Submit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitP4Submit)
		return { is = "git p4 submit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitP4Submit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "p4", "submit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitP4Submit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitP4Submit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitP4Submit)
		return made({ words.checked_text(value) }, {})
	end
	M.p4_submit = command
end

--: OfGitP4Sync = { is = "git p4 sync", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitP4Sync, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitP4Sync)
		return { is = "git p4 sync", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitP4Sync))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "p4", "sync" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitP4Sync)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitP4Sync)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitP4Sync)
		return made({ words.checked_text(value) }, {})
	end
	M.p4_sync = command
end

--: OfGitP4Unshelve = { is = "git p4 unshelve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitP4Unshelve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitP4Unshelve)
		return { is = "git p4 unshelve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitP4Unshelve))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "p4", "unshelve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitP4Unshelve)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitP4Unshelve)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitP4Unshelve)
		return made({ words.checked_text(value) }, {})
	end
	M.p4_unshelve = command
end

--: OfGitPackObjects = { is = "git pack-objects", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitPackObjects, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitPackObjects)
		return { is = "git pack-objects", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitPackObjects))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "pack-objects" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitPackObjects)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitPackObjects)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitPackObjects)
		return made({ words.checked_text(value) }, {})
	end
	function command.stdout()
		--: returns(OfGitPackObjects)
		return made({ "--stdout" }, {})
	end
	function command.revs()
		--: returns(OfGitPackObjects)
		return made({ "--revs" }, {})
	end
	function command.unpacked()
		--: returns(OfGitPackObjects)
		return made({ "--unpacked" }, {})
	end
	function command.all()
		--: returns(OfGitPackObjects)
		return made({ "--all" }, {})
	end
	function command.include_tag()
		--: returns(OfGitPackObjects)
		return made({ "--include-tag" }, {})
	end
	function command.stdin_packs(value)
		--: is(value, Optional(String))
		--: returns(OfGitPackObjects)
		if value then return made({ "--stdin-packs=" .. words.checked_text(value) }, {  }) end return made({ "--stdin-packs" }, {})
	end
	function command.cruft()
		--: returns(OfGitPackObjects)
		return made({ "--cruft" }, {})
	end
	function command.cruft_expiration(value)
		--: is(value, String)
		--: returns(OfGitPackObjects)
		return made({ "--cruft-expiration=" .. words.checked_text(value) }, {  })
	end
	function command.window(value)
		--: is(value, Number)
		--: returns(OfGitPackObjects)
		return made({ "--window=" .. words.text_from_number(value) }, {  })
	end
	function command.depth(value)
		--: is(value, Number)
		--: returns(OfGitPackObjects)
		return made({ "--depth=" .. words.text_from_number(value) }, {  })
	end
	function command.window_memory(value)
		--: is(value, Number)
		--: returns(OfGitPackObjects)
		return made({ "--window-memory=" .. words.text_from_number(value) }, {  })
	end
	function command.max_pack_size(value)
		--: is(value, Number)
		--: returns(OfGitPackObjects)
		return made({ "--max-pack-size=" .. words.text_from_number(value) }, {  })
	end
	function command.honor_pack_keep()
		--: returns(OfGitPackObjects)
		return made({ "--honor-pack-keep" }, {})
	end
	function command.keep_pack(value)
		--: is(value, String)
		--: returns(OfGitPackObjects)
		return made({ "--keep-pack=" .. words.checked_text(value) }, {  })
	end
	function command.incremental()
		--: returns(OfGitPackObjects)
		return made({ "--incremental" }, {})
	end
	function command.local_()
		--: returns(OfGitPackObjects)
		return made({ "--local" }, {})
	end
	function command.non_empty()
		--: returns(OfGitPackObjects)
		return made({ "--non-empty" }, {})
	end
	function command.progress()
		--: returns(OfGitPackObjects)
		return made({ "--progress" }, {})
	end
	function command.all_progress()
		--: returns(OfGitPackObjects)
		return made({ "--all-progress" }, {})
	end
	function command.all_progress_implied()
		--: returns(OfGitPackObjects)
		return made({ "--all-progress-implied" }, {})
	end
	function command.q()
		--: returns(OfGitPackObjects)
		return made({ "-q" }, {})
	end
	function command.no_reuse_delta()
		--: returns(OfGitPackObjects)
		return made({ "--no-reuse-delta" }, {})
	end
	function command.no_reuse_object()
		--: returns(OfGitPackObjects)
		return made({ "--no-reuse-object" }, {})
	end
	function command.compression(value)
		--: is(value, Number)
		--: returns(OfGitPackObjects)
		return made({ "--compression=" .. words.text_from_number(value) }, {  })
	end
	function command.sparse()
		--: returns(OfGitPackObjects)
		return made({ "--sparse" }, {})
	end
	function command.no_sparse()
		--: returns(OfGitPackObjects)
		return made({ "--no-sparse" }, {})
	end
	function command.thin()
		--: returns(OfGitPackObjects)
		return made({ "--thin" }, {})
	end
	function command.shallow()
		--: returns(OfGitPackObjects)
		return made({ "--shallow" }, {})
	end
	function command.delta_base_offset()
		--: returns(OfGitPackObjects)
		return made({ "--delta-base-offset" }, {})
	end
	function command.threads(value)
		--: is(value, Number)
		--: returns(OfGitPackObjects)
		return made({ "--threads=" .. words.text_from_number(value) }, {  })
	end
	function command.index_version(value)
		--: is(value, String)
		--: returns(OfGitPackObjects)
		return made({ "--index-version=" .. words.checked_text(value) }, {  })
	end
	function command.keep_true_parents()
		--: returns(OfGitPackObjects)
		return made({ "--keep-true-parents" }, {})
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfGitPackObjects)
		return made({ "--filter=" .. words.checked_text(value) }, {  })
	end
	function command.no_filter()
		--: returns(OfGitPackObjects)
		return made({ "--no-filter" }, {})
	end
	function command.missing(value)
		--: is(value, String)
		--: returns(OfGitPackObjects)
		return made({ "--missing=" .. words.checked_text(value) }, {  })
	end
	function command.exclude_promisor_objects()
		--: returns(OfGitPackObjects)
		return made({ "--exclude-promisor-objects" }, {})
	end
	function command.keep_unreachable()
		--: returns(OfGitPackObjects)
		return made({ "--keep-unreachable" }, {})
	end
	function command.pack_loose_unreachable()
		--: returns(OfGitPackObjects)
		return made({ "--pack-loose-unreachable" }, {})
	end
	function command.unpack_unreachable()
		--: returns(OfGitPackObjects)
		return made({ "--unpack-unreachable" }, {})
	end
	function command.delta_islands()
		--: returns(OfGitPackObjects)
		return made({ "--delta-islands" }, {})
	end
	function command.name_hash_version(value)
		--: is(value, Number)
		--: returns(OfGitPackObjects)
		return made({ "--name-hash-version=" .. words.text_from_number(value) }, {  })
	end
	function command.path_walk()
		--: returns(OfGitPackObjects)
		return made({ "--path-walk" }, {})
	end
	M.pack_objects = command
end

--: OfGitPackRedundant = { is = "git pack-redundant", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitPackRedundant, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitPackRedundant)
		return { is = "git pack-redundant", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitPackRedundant))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "pack-redundant" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitPackRedundant)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitPackRedundant)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitPackRedundant)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfGitPackRedundant)
		return made({ "--all" }, {})
	end
	function command.alt_odb()
		--: returns(OfGitPackRedundant)
		return made({ "--alt-odb" }, {})
	end
	function command.verbose()
		--: returns(OfGitPackRedundant)
		return made({ "--verbose" }, {})
	end
	M.pack_redundant = command
end

--: OfGitPackRefs = { is = "git pack-refs", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitPackRefs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitPackRefs)
		return { is = "git pack-refs", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitPackRefs))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "pack-refs" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitPackRefs)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitPackRefs)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitPackRefs)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfGitPackRefs)
		return made({ "--all" }, {})
	end
	function command.no_prune()
		--: returns(OfGitPackRefs)
		return made({ "--no-prune" }, {})
	end
	function command.auto()
		--: returns(OfGitPackRefs)
		return made({ "--auto" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfGitPackRefs)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfGitPackRefs)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.pack_refs = command
end

--: OfGitPatchId = { is = "git patch-id", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitPatchId, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitPatchId)
		return { is = "git patch-id", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitPatchId))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "patch-id" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitPatchId)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitPatchId)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitPatchId)
		return made({ words.checked_text(value) }, {})
	end
	function command.verbatim()
		--: returns(OfGitPatchId)
		return made({ "--verbatim" }, {})
	end
	function command.stable()
		--: returns(OfGitPatchId)
		return made({ "--stable" }, {})
	end
	function command.unstable()
		--: returns(OfGitPatchId)
		return made({ "--unstable" }, {})
	end
	M.patch_id = command
end

--: OfGitPrune = { is = "git prune", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitPrune, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitPrune)
		return { is = "git prune", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitPrune))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "prune" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitPrune)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitPrune)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitPrune)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfGitPrune)
		return made({ "--dry-run" }, {})
	end
	function command.verbose()
		--: returns(OfGitPrune)
		return made({ "--verbose" }, {})
	end
	function command.progress()
		--: returns(OfGitPrune)
		return made({ "--progress" }, {})
	end
	function command.expire(value)
		--: is(value, String)
		--: returns(OfGitPrune)
		return made({ "--expire", words.checked_text(value) }, {  })
	end
	M.prune = command
end

--: OfGitPrunePacked = { is = "git prune-packed", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitPrunePacked, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitPrunePacked)
		return { is = "git prune-packed", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitPrunePacked))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "prune-packed" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitPrunePacked)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitPrunePacked)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitPrunePacked)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfGitPrunePacked)
		return made({ "--dry-run" }, {})
	end
	function command.quiet()
		--: returns(OfGitPrunePacked)
		return made({ "--quiet" }, {})
	end
	function command.dry_run_()
		--: returns(OfGitPrunePacked)
		return made({ "--dry-run" }, {})
	end
	function command.quiet_()
		--: returns(OfGitPrunePacked)
		return made({ "--quiet" }, {})
	end
	M.prune_packed = command
end

--: OfGitPull = { is = "git pull", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitPull)
		return { is = "git pull", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitPull))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "pull" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitPull)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfGitPull)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfGitPull)
		return made({ "--verbose" }, {})
	end
	function command.recurse_submodules(value)
		--: is(value, Optional(OneOf("yes", "on-demand", "no")))
		--: returns(OfGitPull)
		if value then return made({ "--recurse-submodules=" .. value }, {  }) end return made({ "--recurse-submodules" }, {})
	end
	function command.no_recurse_submodules()
		--: returns(OfGitPull)
		return made({ "--no-recurse-submodules" }, {})
	end
	function command.commit()
		--: returns(OfGitPull)
		return made({ "--commit" }, {})
	end
	function command.no_commit()
		--: returns(OfGitPull)
		return made({ "--no-commit" }, {})
	end
	function command.edit()
		--: returns(OfGitPull)
		return made({ "--edit" }, {})
	end
	function command.no_edit()
		--: returns(OfGitPull)
		return made({ "--no-edit" }, {})
	end
	function command.cleanup(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ "--cleanup=" .. words.checked_text(value) }, {  })
	end
	function command.ff_only()
		--: returns(OfGitPull)
		return made({ "--ff-only" }, {})
	end
	function command.ff()
		--: returns(OfGitPull)
		return made({ "--ff" }, {})
	end
	function command.no_ff()
		--: returns(OfGitPull)
		return made({ "--no-ff" }, {})
	end
	function command.gpg_sign(value)
		--: is(value, Optional(String))
		--: returns(OfGitPull)
		if value then return made({ "--gpg-sign=" .. words.checked_text(value) }, {  }) end return made({ "--gpg-sign" }, {})
	end
	function command.no_gpg_sign()
		--: returns(OfGitPull)
		return made({ "--no-gpg-sign" }, {})
	end
	function command.log(value)
		--: is(value, Optional(Number))
		--: returns(OfGitPull)
		if value then return made({ "--log=" .. words.text_from_number(value) }, {  }) end return made({ "--log" }, {})
	end
	function command.no_log()
		--: returns(OfGitPull)
		return made({ "--no-log" }, {})
	end
	function command.signoff()
		--: returns(OfGitPull)
		return made({ "--signoff" }, {})
	end
	function command.no_signoff()
		--: returns(OfGitPull)
		return made({ "--no-signoff" }, {})
	end
	function command.stat()
		--: returns(OfGitPull)
		return made({ "--stat" }, {})
	end
	function command.no_stat()
		--: returns(OfGitPull)
		return made({ "--no-stat" }, {})
	end
	function command.compact_summary()
		--: returns(OfGitPull)
		return made({ "--compact-summary" }, {})
	end
	function command.squash()
		--: returns(OfGitPull)
		return made({ "--squash" }, {})
	end
	function command.no_squash()
		--: returns(OfGitPull)
		return made({ "--no-squash" }, {})
	end
	function command.verify()
		--: returns(OfGitPull)
		return made({ "--verify" }, {})
	end
	function command.no_verify()
		--: returns(OfGitPull)
		return made({ "--no-verify" }, {})
	end
	function command.strategy(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ "--strategy=" .. words.checked_text(value) }, {  })
	end
	function command.strategy_option(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ "--strategy-option=" .. words.checked_text(value) }, {  })
	end
	function command.verify_signatures()
		--: returns(OfGitPull)
		return made({ "--verify-signatures" }, {})
	end
	function command.no_verify_signatures()
		--: returns(OfGitPull)
		return made({ "--no-verify-signatures" }, {})
	end
	function command.summary()
		--: returns(OfGitPull)
		return made({ "--summary" }, {})
	end
	function command.no_summary()
		--: returns(OfGitPull)
		return made({ "--no-summary" }, {})
	end
	function command.autostash()
		--: returns(OfGitPull)
		return made({ "--autostash" }, {})
	end
	function command.no_autostash()
		--: returns(OfGitPull)
		return made({ "--no-autostash" }, {})
	end
	function command.allow_unrelated_histories()
		--: returns(OfGitPull)
		return made({ "--allow-unrelated-histories" }, {})
	end
	function command.rebase(value)
		--: is(value, Optional(OneOf("true", "merges", "false", "interactive")))
		--: returns(OfGitPull)
		if value then return made({ "--rebase=" .. value }, {  }) end return made({ "--rebase" }, {})
	end
	function command.no_rebase()
		--: returns(OfGitPull)
		return made({ "--no-rebase" }, {})
	end
	function command.all()
		--: returns(OfGitPull)
		return made({ "--all" }, {})
	end
	function command.no_all()
		--: returns(OfGitPull)
		return made({ "--no-all" }, {})
	end
	function command.append()
		--: returns(OfGitPull)
		return made({ "--append" }, {})
	end
	function command.atomic()
		--: returns(OfGitPull)
		return made({ "--atomic" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ "--depth=" .. words.checked_text(value) }, {  })
	end
	function command.deepen(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ "--deepen=" .. words.checked_text(value) }, {  })
	end
	function command.shallow_since(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ "--shallow-since=" .. words.checked_text(value) }, {  })
	end
	function command.shallow_exclude(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ "--shallow-exclude=" .. words.checked_text(value) }, {  })
	end
	function command.unshallow()
		--: returns(OfGitPull)
		return made({ "--unshallow" }, {})
	end
	function command.update_shallow()
		--: returns(OfGitPull)
		return made({ "--update-shallow" }, {})
	end
	function command.negotiation_restrict(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ "--negotiation-restrict=" .. words.checked_text(value) }, {  })
	end
	function command.negotiation_tip(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ "--negotiation-tip=" .. words.checked_text(value) }, {  })
	end
	function command.negotiation_include(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ "--negotiation-include=" .. words.checked_text(value) }, {  })
	end
	function command.negotiate_only()
		--: returns(OfGitPull)
		return made({ "--negotiate-only" }, {})
	end
	function command.dry_run()
		--: returns(OfGitPull)
		return made({ "--dry-run" }, {})
	end
	function command.porcelain()
		--: returns(OfGitPull)
		return made({ "--porcelain" }, {})
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ "--filter=" .. words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfGitPull)
		return made({ "--force" }, {})
	end
	function command.keep()
		--: returns(OfGitPull)
		return made({ "--keep" }, {})
	end
	function command.prefetch()
		--: returns(OfGitPull)
		return made({ "--prefetch" }, {})
	end
	function command.prune()
		--: returns(OfGitPull)
		return made({ "--prune" }, {})
	end
	function command.no_tags()
		--: returns(OfGitPull)
		return made({ "--no-tags" }, {})
	end
	function command.refmap(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ "--refmap=" .. words.checked_text(value) }, {  })
	end
	function command.tags()
		--: returns(OfGitPull)
		return made({ "--tags" }, {})
	end
	function command.jobs(value)
		--: is(value, Number)
		--: returns(OfGitPull)
		return made({ "--jobs=" .. words.text_from_number(value) }, {  })
	end
	function command.set_upstream()
		--: returns(OfGitPull)
		return made({ "--set-upstream" }, {})
	end
	function command.upload_pack(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ "--upload-pack", words.checked_text(value) }, {  })
	end
	function command.progress()
		--: returns(OfGitPull)
		return made({ "--progress" }, {})
	end
	function command.server_option(value)
		--: is(value, String)
		--: returns(OfGitPull)
		return made({ "--server-option=" .. words.checked_text(value) }, {  })
	end
	function command.show_forced_updates()
		--: returns(OfGitPull)
		return made({ "--show-forced-updates" }, {})
	end
	function command.no_show_forced_updates()
		--: returns(OfGitPull)
		return made({ "--no-show-forced-updates" }, {})
	end
	function command.ipv4()
		--: returns(OfGitPull)
		return made({ "--ipv4" }, {})
	end
	function command.ipv6()
		--: returns(OfGitPull)
		return made({ "--ipv6" }, {})
	end
	M.pull = command
end

--: OfGitPush = { is = "git push", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitPush)
		return { is = "git push", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitPush))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "push" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitPush)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitPush)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitPush)
		return made({ words.checked_text(value) }, {})
	end
	function command.branches()
		--: returns(OfGitPush)
		return made({ "--branches" }, {})
	end
	function command.dry_run()
		--: returns(OfGitPush)
		return made({ "--dry-run" }, {})
	end
	function command.all()
		--: returns(OfGitPush)
		return made({ "--all" }, {})
	end
	function command.branches_()
		--: returns(OfGitPush)
		return made({ "--branches" }, {})
	end
	function command.prune()
		--: returns(OfGitPush)
		return made({ "--prune" }, {})
	end
	function command.mirror()
		--: returns(OfGitPush)
		return made({ "--mirror" }, {})
	end
	function command.dry_run_()
		--: returns(OfGitPush)
		return made({ "--dry-run" }, {})
	end
	function command.porcelain()
		--: returns(OfGitPush)
		return made({ "--porcelain" }, {})
	end
	function command.delete()
		--: returns(OfGitPush)
		return made({ "--delete" }, {})
	end
	function command.tags()
		--: returns(OfGitPush)
		return made({ "--tags" }, {})
	end
	function command.follow_tags()
		--: returns(OfGitPush)
		return made({ "--follow-tags" }, {})
	end
	function command.signed()
		--: returns(OfGitPush)
		return made({ "--signed" }, {})
	end
	function command.no_signed()
		--: returns(OfGitPush)
		return made({ "--no-signed" }, {})
	end
	function command.signed_(value)
		--: is(value, OneOf("true", "false", "if-asked"))
		--: returns(OfGitPush)
		return made({ "--signed=" .. value }, {  })
	end
	function command.atomic()
		--: returns(OfGitPush)
		return made({ "--atomic" }, {})
	end
	function command.no_atomic()
		--: returns(OfGitPush)
		return made({ "--no-atomic" }, {})
	end
	function command.push_option(value)
		--: is(value, String)
		--: returns(OfGitPush)
		return made({ "--push-option=" .. words.checked_text(value) }, {  })
	end
	function command.receive_pack(value)
		--: is(value, String)
		--: returns(OfGitPush)
		return made({ "--receive-pack=" .. words.checked_text(value) }, {  })
	end
	function command.exec(value)
		--: is(value, String)
		--: returns(OfGitPush)
		return made({ "--exec=" .. words.checked_text(value) }, {  })
	end
	function command.force_with_lease()
		--: returns(OfGitPush)
		return made({ "--force-with-lease" }, {})
	end
	function command.no_force_with_lease()
		--: returns(OfGitPush)
		return made({ "--no-force-with-lease" }, {})
	end
	function command.force_with_lease_(value)
		--: is(value, String)
		--: returns(OfGitPush)
		return made({ "--force-with-lease=" .. words.checked_text(value) }, {  })
	end
	function command.force_with_lease__(value)
		--: is(value, String)
		--: returns(OfGitPush)
		return made({ "--force-with-lease=" .. words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfGitPush)
		return made({ "--force" }, {})
	end
	function command.force_if_includes()
		--: returns(OfGitPush)
		return made({ "--force-if-includes" }, {})
	end
	function command.no_force_if_includes()
		--: returns(OfGitPush)
		return made({ "--no-force-if-includes" }, {})
	end
	function command.repo(value)
		--: is(value, String)
		--: returns(OfGitPush)
		return made({ "--repo=" .. words.checked_text(value) }, {  })
	end
	function command.set_upstream()
		--: returns(OfGitPush)
		return made({ "--set-upstream" }, {})
	end
	function command.thin()
		--: returns(OfGitPush)
		return made({ "--thin" }, {})
	end
	function command.no_thin()
		--: returns(OfGitPush)
		return made({ "--no-thin" }, {})
	end
	function command.quiet()
		--: returns(OfGitPush)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfGitPush)
		return made({ "--verbose" }, {})
	end
	function command.progress()
		--: returns(OfGitPush)
		return made({ "--progress" }, {})
	end
	function command.no_recurse_submodules()
		--: returns(OfGitPush)
		return made({ "--no-recurse-submodules" }, {})
	end
	function command.recurse_submodules(value)
		--: is(value, OneOf("check", "on-demand", "only", "no"))
		--: returns(OfGitPush)
		return made({ "--recurse-submodules=" .. value }, {  })
	end
	function command.verify()
		--: returns(OfGitPush)
		return made({ "--verify" }, {})
	end
	function command.no_verify()
		--: returns(OfGitPush)
		return made({ "--no-verify" }, {})
	end
	function command.ipv4()
		--: returns(OfGitPush)
		return made({ "--ipv4" }, {})
	end
	function command.ipv6()
		--: returns(OfGitPush)
		return made({ "--ipv6" }, {})
	end
	M.push = command
end

--: OfGitQuiltimport = { is = "git quiltimport", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitQuiltimport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitQuiltimport)
		return { is = "git quiltimport", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitQuiltimport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "quiltimport" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitQuiltimport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitQuiltimport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitQuiltimport)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfGitQuiltimport)
		return made({ "--dry-run" }, {})
	end
	function command.dry_run_()
		--: returns(OfGitQuiltimport)
		return made({ "--dry-run" }, {})
	end
	function command.author(value, value_2, value_3)
		--: is(value, String); is(value_2, String); is(value_3, String)
		--: returns(OfGitQuiltimport)
		return made({ "--author", words.checked_text(value), words.checked_text(value_2), words.checked_text(value_3) }, {  })
	end
	function command.patches(value)
		--: is(value, Place)
		--: returns(OfGitQuiltimport)
		return made({ "--patches", value.path }, { value })
	end
	function command.series(value)
		--: is(value, Place)
		--: returns(OfGitQuiltimport)
		return made({ "--series", value.path }, { value })
	end
	function command.keep_non_patch()
		--: returns(OfGitQuiltimport)
		return made({ "--keep-non-patch" }, {})
	end
	M.quiltimport = command
end

--: OfGitRangeDiff = { is = "git range-diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRangeDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRangeDiff)
		return { is = "git range-diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRangeDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "range-diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRangeDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRangeDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRangeDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfGitRangeDiff)
		if value then return made({ "--color" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.no_color()
		--: returns(OfGitRangeDiff)
		return made({ "--no-color" }, {})
	end
	function command.no_dual_color()
		--: returns(OfGitRangeDiff)
		return made({ "--no-dual-color" }, {})
	end
	function command.creation_factor(value)
		--: is(value, String)
		--: returns(OfGitRangeDiff)
		return made({ "--creation-factor=" .. words.checked_text(value) }, {  })
	end
	function command.left_only()
		--: returns(OfGitRangeDiff)
		return made({ "--left-only" }, {})
	end
	function command.right_only()
		--: returns(OfGitRangeDiff)
		return made({ "--right-only" }, {})
	end
	function command.diff_merges(value)
		--: is(value, String)
		--: returns(OfGitRangeDiff)
		return made({ "--diff-merges=" .. words.checked_text(value) }, {  })
	end
	function command.remerge_diff()
		--: returns(OfGitRangeDiff)
		return made({ "--remerge-diff" }, {})
	end
	function command.notes(value)
		--: is(value, Optional(String))
		--: returns(OfGitRangeDiff)
		if value then return made({ "--notes=" .. words.checked_text(value) }, {  }) end return made({ "--notes" }, {})
	end
	function command.no_notes()
		--: returns(OfGitRangeDiff)
		return made({ "--no-notes" }, {})
	end
	M.range_diff = command
end

--: OfGitReadTree = { is = "git read-tree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitReadTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitReadTree)
		return { is = "git read-tree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitReadTree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "read-tree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitReadTree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitReadTree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitReadTree)
		return made({ words.checked_text(value) }, {})
	end
	function command.m()
		--: returns(OfGitReadTree)
		return made({ "-m" }, {})
	end
	function command.reset()
		--: returns(OfGitReadTree)
		return made({ "--reset" }, {})
	end
	function command.u()
		--: returns(OfGitReadTree)
		return made({ "-u" }, {})
	end
	function command.i()
		--: returns(OfGitReadTree)
		return made({ "-i" }, {})
	end
	function command.dry_run()
		--: returns(OfGitReadTree)
		return made({ "--dry-run" }, {})
	end
	function command.v()
		--: returns(OfGitReadTree)
		return made({ "-v" }, {})
	end
	function command.trivial()
		--: returns(OfGitReadTree)
		return made({ "--trivial" }, {})
	end
	function command.aggressive()
		--: returns(OfGitReadTree)
		return made({ "--aggressive" }, {})
	end
	function command.prefix(value)
		--: is(value, String)
		--: returns(OfGitReadTree)
		return made({ "--prefix=" .. words.checked_text(value) }, {  })
	end
	function command.index_output(value)
		--: is(value, Place)
		--: returns(OfGitReadTree)
		return made({ "--index-output=" .. value.path }, { value })
	end
	function command.recurse_submodules()
		--: returns(OfGitReadTree)
		return made({ "--recurse-submodules" }, {})
	end
	function command.no_recurse_submodules()
		--: returns(OfGitReadTree)
		return made({ "--no-recurse-submodules" }, {})
	end
	function command.no_sparse_checkout()
		--: returns(OfGitReadTree)
		return made({ "--no-sparse-checkout" }, {})
	end
	function command.empty()
		--: returns(OfGitReadTree)
		return made({ "--empty" }, {})
	end
	function command.quiet()
		--: returns(OfGitReadTree)
		return made({ "--quiet" }, {})
	end
	M.read_tree = command
end

--: OfGitRebase = { is = "git rebase", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRebase)
		return { is = "git rebase", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRebase))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "rebase" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRebase)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRebase)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRebase)
		return made({ words.checked_text(value) }, {})
	end
	function command.interactive()
		--: returns(OfGitRebase)
		return made({ "--interactive" }, {})
	end
	function command.exec(value)
		--: is(value, String)
		--: returns(OfGitRebase)
		return made({ "--exec", words.checked_text(value) }, {  })
	end
	function command.continue()
		--: returns(OfGitRebase)
		return made({ "--continue" }, {})
	end
	function command.skip()
		--: returns(OfGitRebase)
		return made({ "--skip" }, {})
	end
	function command.abort()
		--: returns(OfGitRebase)
		return made({ "--abort" }, {})
	end
	function command.quit()
		--: returns(OfGitRebase)
		return made({ "--quit" }, {})
	end
	function command.edit_todo()
		--: returns(OfGitRebase)
		return made({ "--edit-todo" }, {})
	end
	function command.show_current_patch()
		--: returns(OfGitRebase)
		return made({ "--show-current-patch" }, {})
	end
	function command.onto(value)
		--: is(value, String)
		--: returns(OfGitRebase)
		return made({ "--onto", words.checked_text(value) }, {  })
	end
	function command.keep_base()
		--: returns(OfGitRebase)
		return made({ "--keep-base" }, {})
	end
	function command.apply()
		--: returns(OfGitRebase)
		return made({ "--apply" }, {})
	end
	function command.empty(value)
		--: is(value, OneOf("drop", "keep", "stop"))
		--: returns(OfGitRebase)
		return made({ "--empty=" .. value }, {  })
	end
	function command.no_keep_empty()
		--: returns(OfGitRebase)
		return made({ "--no-keep-empty" }, {})
	end
	function command.keep_empty()
		--: returns(OfGitRebase)
		return made({ "--keep-empty" }, {})
	end
	function command.reapply_cherry_picks()
		--: returns(OfGitRebase)
		return made({ "--reapply-cherry-picks" }, {})
	end
	function command.no_reapply_cherry_picks()
		--: returns(OfGitRebase)
		return made({ "--no-reapply-cherry-picks" }, {})
	end
	function command.allow_empty_message()
		--: returns(OfGitRebase)
		return made({ "--allow-empty-message" }, {})
	end
	function command.merge()
		--: returns(OfGitRebase)
		return made({ "--merge" }, {})
	end
	function command.strategy(value)
		--: is(value, String)
		--: returns(OfGitRebase)
		return made({ "--strategy=" .. words.checked_text(value) }, {  })
	end
	function command.strategy_option(value)
		--: is(value, String)
		--: returns(OfGitRebase)
		return made({ "--strategy-option=" .. words.checked_text(value) }, {  })
	end
	function command.rerere_autoupdate()
		--: returns(OfGitRebase)
		return made({ "--rerere-autoupdate" }, {})
	end
	function command.no_rerere_autoupdate()
		--: returns(OfGitRebase)
		return made({ "--no-rerere-autoupdate" }, {})
	end
	function command.gpg_sign(value)
		--: is(value, Optional(String))
		--: returns(OfGitRebase)
		if value then return made({ "--gpg-sign=" .. words.checked_text(value) }, {  }) end return made({ "--gpg-sign" }, {})
	end
	function command.no_gpg_sign()
		--: returns(OfGitRebase)
		return made({ "--no-gpg-sign" }, {})
	end
	function command.quiet()
		--: returns(OfGitRebase)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfGitRebase)
		return made({ "--verbose" }, {})
	end
	function command.stat()
		--: returns(OfGitRebase)
		return made({ "--stat" }, {})
	end
	function command.no_stat()
		--: returns(OfGitRebase)
		return made({ "--no-stat" }, {})
	end
	function command.no_verify()
		--: returns(OfGitRebase)
		return made({ "--no-verify" }, {})
	end
	function command.verify()
		--: returns(OfGitRebase)
		return made({ "--verify" }, {})
	end
	function command.C(value)
		--: is(value, Number)
		--: returns(OfGitRebase)
		return made({ "-C" .. words.text_from_number(value) }, {  })
	end
	function command.no_ff()
		--: returns(OfGitRebase)
		return made({ "--no-ff" }, {})
	end
	function command.force_rebase()
		--: returns(OfGitRebase)
		return made({ "--force-rebase" }, {})
	end
	function command.fork_point()
		--: returns(OfGitRebase)
		return made({ "--fork-point" }, {})
	end
	function command.no_fork_point()
		--: returns(OfGitRebase)
		return made({ "--no-fork-point" }, {})
	end
	function command.ignore_whitespace()
		--: returns(OfGitRebase)
		return made({ "--ignore-whitespace" }, {})
	end
	function command.whitespace(value)
		--: is(value, String)
		--: returns(OfGitRebase)
		return made({ "--whitespace=" .. words.checked_text(value) }, {  })
	end
	function command.committer_date_is_author_date()
		--: returns(OfGitRebase)
		return made({ "--committer-date-is-author-date" }, {})
	end
	function command.ignore_date()
		--: returns(OfGitRebase)
		return made({ "--ignore-date" }, {})
	end
	function command.reset_author_date()
		--: returns(OfGitRebase)
		return made({ "--reset-author-date" }, {})
	end
	function command.signoff()
		--: returns(OfGitRebase)
		return made({ "--signoff" }, {})
	end
	function command.trailer(value)
		--: is(value, String)
		--: returns(OfGitRebase)
		return made({ "--trailer=" .. words.checked_text(value) }, {  })
	end
	function command.interactive_()
		--: returns(OfGitRebase)
		return made({ "--interactive" }, {})
	end
	function command.rebase_merges(value)
		--: is(value, Optional(OneOf("rebase-cousins", "no-rebase-cousins")))
		--: returns(OfGitRebase)
		if value then return made({ "--rebase-merges=" .. value }, {  }) end return made({ "--rebase-merges" }, {})
	end
	function command.no_rebase_merges()
		--: returns(OfGitRebase)
		return made({ "--no-rebase-merges" }, {})
	end
	function command.exec_(value)
		--: is(value, String)
		--: returns(OfGitRebase)
		return made({ "--exec", words.checked_text(value) }, {  })
	end
	function command.root()
		--: returns(OfGitRebase)
		return made({ "--root" }, {})
	end
	function command.autosquash()
		--: returns(OfGitRebase)
		return made({ "--autosquash" }, {})
	end
	function command.no_autosquash()
		--: returns(OfGitRebase)
		return made({ "--no-autosquash" }, {})
	end
	function command.autostash()
		--: returns(OfGitRebase)
		return made({ "--autostash" }, {})
	end
	function command.no_autostash()
		--: returns(OfGitRebase)
		return made({ "--no-autostash" }, {})
	end
	function command.reschedule_failed_exec()
		--: returns(OfGitRebase)
		return made({ "--reschedule-failed-exec" }, {})
	end
	function command.no_reschedule_failed_exec()
		--: returns(OfGitRebase)
		return made({ "--no-reschedule-failed-exec" }, {})
	end
	function command.update_refs()
		--: returns(OfGitRebase)
		return made({ "--update-refs" }, {})
	end
	function command.no_update_refs()
		--: returns(OfGitRebase)
		return made({ "--no-update-refs" }, {})
	end
	M.rebase = command
end

--: OfGitReceivePack = { is = "git receive-pack", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitReceivePack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitReceivePack)
		return { is = "git receive-pack", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitReceivePack))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "receive-pack" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitReceivePack)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitReceivePack)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitReceivePack)
		return made({ words.checked_text(value) }, {})
	end
	function command.http_backend_info_refs()
		--: returns(OfGitReceivePack)
		return made({ "--http-backend-info-refs" }, {})
	end
	function command.skip_connectivity_check()
		--: returns(OfGitReceivePack)
		return made({ "--skip-connectivity-check" }, {})
	end
	M.receive_pack = command
end

--: OfGitReflog = { is = "git reflog", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitReflog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitReflog)
		return { is = "git reflog", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitReflog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "reflog" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitReflog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitReflog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitReflog)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfGitReflog)
		return made({ "--all" }, {})
	end
	function command.single_worktree()
		--: returns(OfGitReflog)
		return made({ "--single-worktree" }, {})
	end
	function command.expire(value)
		--: is(value, String)
		--: returns(OfGitReflog)
		return made({ "--expire=" .. words.checked_text(value) }, {  })
	end
	function command.expire_unreachable(value)
		--: is(value, String)
		--: returns(OfGitReflog)
		return made({ "--expire-unreachable=" .. words.checked_text(value) }, {  })
	end
	function command.updateref()
		--: returns(OfGitReflog)
		return made({ "--updateref" }, {})
	end
	function command.rewrite()
		--: returns(OfGitReflog)
		return made({ "--rewrite" }, {})
	end
	function command.stale_fix()
		--: returns(OfGitReflog)
		return made({ "--stale-fix" }, {})
	end
	function command.dry_run()
		--: returns(OfGitReflog)
		return made({ "--dry-run" }, {})
	end
	function command.verbose()
		--: returns(OfGitReflog)
		return made({ "--verbose" }, {})
	end
	M.reflog = command
end

--: OfGitRefs = { is = "git refs", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRefs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRefs)
		return { is = "git refs", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRefs))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "refs" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRefs)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRefs)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRefs)
		return made({ words.checked_text(value) }, {})
	end
	function command.no_reflog()
		--: returns(OfGitRefs)
		return made({ "--no-reflog" }, {})
	end
	function command.perl()
		--: returns(OfGitRefs)
		return made({ "--perl" }, {})
	end
	function command.python()
		--: returns(OfGitRefs)
		return made({ "--python" }, {})
	end
	function command.tcl()
		--: returns(OfGitRefs)
		return made({ "--tcl" }, {})
	end
	function command.ref_format(value)
		--: is(value, String)
		--: returns(OfGitRefs)
		return made({ "--ref-format=" .. words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfGitRefs)
		return made({ "--dry-run" }, {})
	end
	function command.reflog()
		--: returns(OfGitRefs)
		return made({ "--reflog" }, {})
	end
	function command.no_reflog_()
		--: returns(OfGitRefs)
		return made({ "--no-reflog" }, {})
	end
	function command.strict()
		--: returns(OfGitRefs)
		return made({ "--strict" }, {})
	end
	function command.verbose()
		--: returns(OfGitRefs)
		return made({ "--verbose" }, {})
	end
	function command.stdin()
		--: returns(OfGitRefs)
		return made({ "--stdin" }, {})
	end
	function command.count(value)
		--: is(value, Number)
		--: returns(OfGitRefs)
		return made({ "--count=" .. words.text_from_number(value) }, {  })
	end
	function command.sort(value)
		--: is(value, String)
		--: returns(OfGitRefs)
		return made({ "--sort=" .. words.checked_text(value) }, {  })
	end
	function command.format(value)
		--: is(value, Optional(String))
		--: returns(OfGitRefs)
		if value then return made({ "--format=" .. words.checked_text(value) }, {  }) end return made({ "--format" }, {})
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfGitRefs)
		if value then return made({ "--color=" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.shell()
		--: returns(OfGitRefs)
		return made({ "--shell" }, {})
	end
	function command.perl_()
		--: returns(OfGitRefs)
		return made({ "--perl" }, {})
	end
	function command.python_()
		--: returns(OfGitRefs)
		return made({ "--python" }, {})
	end
	function command.tcl_()
		--: returns(OfGitRefs)
		return made({ "--tcl" }, {})
	end
	function command.points_at(value)
		--: is(value, String)
		--: returns(OfGitRefs)
		return made({ "--points-at=" .. words.checked_text(value) }, {  })
	end
	function command.merged(value)
		--: is(value, Optional(String))
		--: returns(OfGitRefs)
		if value then return made({ "--merged=" .. words.checked_text(value) }, {  }) end return made({ "--merged" }, {})
	end
	function command.no_merged(value)
		--: is(value, Optional(String))
		--: returns(OfGitRefs)
		if value then return made({ "--no-merged=" .. words.checked_text(value) }, {  }) end return made({ "--no-merged" }, {})
	end
	function command.contains(value)
		--: is(value, Optional(String))
		--: returns(OfGitRefs)
		if value then return made({ "--contains=" .. words.checked_text(value) }, {  }) end return made({ "--contains" }, {})
	end
	function command.no_contains(value)
		--: is(value, Optional(String))
		--: returns(OfGitRefs)
		if value then return made({ "--no-contains=" .. words.checked_text(value) }, {  }) end return made({ "--no-contains" }, {})
	end
	function command.ignore_case()
		--: returns(OfGitRefs)
		return made({ "--ignore-case" }, {})
	end
	function command.omit_empty()
		--: returns(OfGitRefs)
		return made({ "--omit-empty" }, {})
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfGitRefs)
		return made({ "--exclude=" .. words.checked_text(value) }, {  })
	end
	function command.include_root_refs()
		--: returns(OfGitRefs)
		return made({ "--include-root-refs" }, {})
	end
	function command.start_after(value)
		--: is(value, String)
		--: returns(OfGitRefs)
		return made({ "--start-after=" .. words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfGitRefs)
		return made({ "--all" }, {})
	end
	function command.no_prune()
		--: returns(OfGitRefs)
		return made({ "--no-prune" }, {})
	end
	function command.auto()
		--: returns(OfGitRefs)
		return made({ "--auto" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfGitRefs)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.create_reflog()
		--: returns(OfGitRefs)
		return made({ "--create-reflog" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfGitRefs)
		return made({ "--message=" .. words.checked_text(value) }, {  })
	end
	function command.no_deref()
		--: returns(OfGitRefs)
		return made({ "--no-deref" }, {})
	end
	M.refs = command
end

--: OfGitRemote = { is = "git remote", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRemote, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRemote)
		return { is = "git remote", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRemote))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "remote" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRemote)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRemote)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRemote)
		return made({ words.checked_text(value) }, {})
	end
	function command.verbose()
		--: returns(OfGitRemote)
		return made({ "--verbose" }, {})
	end
	function command.t(value)
		--: is(value, String)
		--: returns(OfGitRemote)
		return made({ "-t", words.checked_text(value) }, {  })
	end
	function command.m(value)
		--: is(value, String)
		--: returns(OfGitRemote)
		return made({ "-m", words.checked_text(value) }, {  })
	end
	function command.f()
		--: returns(OfGitRemote)
		return made({ "-f" }, {})
	end
	function command.mirror(value)
		--: is(value, OneOf("fetch", "push"))
		--: returns(OfGitRemote)
		return made({ "--mirror" .. value }, {  })
	end
	function command.a()
		--: returns(OfGitRemote)
		return made({ "-a" }, {})
	end
	function command.auto()
		--: returns(OfGitRemote)
		return made({ "--auto" }, {})
	end
	function command.d()
		--: returns(OfGitRemote)
		return made({ "-d" }, {})
	end
	function command.delete()
		--: returns(OfGitRemote)
		return made({ "--delete" }, {})
	end
	function command.add()
		--: returns(OfGitRemote)
		return made({ "--add" }, {})
	end
	function command.push()
		--: returns(OfGitRemote)
		return made({ "--push" }, {})
	end
	function command.all()
		--: returns(OfGitRemote)
		return made({ "--all" }, {})
	end
	function command.n()
		--: returns(OfGitRemote)
		return made({ "-n" }, {})
	end
	function command.dry_run()
		--: returns(OfGitRemote)
		return made({ "--dry-run" }, {})
	end
	function command.p()
		--: returns(OfGitRemote)
		return made({ "-p" }, {})
	end
	function command.prune()
		--: returns(OfGitRemote)
		return made({ "--prune" }, {})
	end
	function command.verbose_()
		--: returns(OfGitRemote)
		return made({ "--verbose" }, {})
	end
	M.remote = command
end

--: OfGitRepack = { is = "git repack", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRepack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRepack)
		return { is = "git repack", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRepack))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "repack" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRepack)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRepack)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRepack)
		return made({ words.checked_text(value) }, {})
	end
	function command.a()
		--: returns(OfGitRepack)
		return made({ "-a" }, {})
	end
	function command.A()
		--: returns(OfGitRepack)
		return made({ "-A" }, {})
	end
	function command.d()
		--: returns(OfGitRepack)
		return made({ "-d" }, {})
	end
	function command.cruft()
		--: returns(OfGitRepack)
		return made({ "--cruft" }, {})
	end
	function command.cruft_expiration(value)
		--: is(value, String)
		--: returns(OfGitRepack)
		return made({ "--cruft-expiration=" .. words.checked_text(value) }, {  })
	end
	function command.max_cruft_size(value)
		--: is(value, Number)
		--: returns(OfGitRepack)
		return made({ "--max-cruft-size=" .. words.text_from_number(value) }, {  })
	end
	function command.combine_cruft_below_size(value)
		--: is(value, Number)
		--: returns(OfGitRepack)
		return made({ "--combine-cruft-below-size=" .. words.text_from_number(value) }, {  })
	end
	function command.expire_to(value)
		--: is(value, Place)
		--: returns(OfGitRepack)
		return made({ "--expire-to=" .. value.path }, { value })
	end
	function command.l()
		--: returns(OfGitRepack)
		return made({ "-l" }, {})
	end
	function command.f()
		--: returns(OfGitRepack)
		return made({ "-f" }, {})
	end
	function command.F()
		--: returns(OfGitRepack)
		return made({ "-F" }, {})
	end
	function command.quiet()
		--: returns(OfGitRepack)
		return made({ "--quiet" }, {})
	end
	function command.n()
		--: returns(OfGitRepack)
		return made({ "-n" }, {})
	end
	function command.window(value)
		--: is(value, Number)
		--: returns(OfGitRepack)
		return made({ "--window=" .. words.text_from_number(value) }, {  })
	end
	function command.depth(value)
		--: is(value, Number)
		--: returns(OfGitRepack)
		return made({ "--depth=" .. words.text_from_number(value) }, {  })
	end
	function command.threads(value)
		--: is(value, Number)
		--: returns(OfGitRepack)
		return made({ "--threads=" .. words.text_from_number(value) }, {  })
	end
	function command.window_memory(value)
		--: is(value, Number)
		--: returns(OfGitRepack)
		return made({ "--window-memory=" .. words.text_from_number(value) }, {  })
	end
	function command.max_pack_size(value)
		--: is(value, Number)
		--: returns(OfGitRepack)
		return made({ "--max-pack-size=" .. words.text_from_number(value) }, {  })
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfGitRepack)
		return made({ "--filter=" .. words.checked_text(value) }, {  })
	end
	function command.filter_to(value)
		--: is(value, Place)
		--: returns(OfGitRepack)
		return made({ "--filter-to=" .. value.path }, { value })
	end
	function command.drop_filtered()
		--: returns(OfGitRepack)
		return made({ "--drop-filtered" }, {})
	end
	function command.dry_run()
		--: returns(OfGitRepack)
		return made({ "--dry-run" }, {})
	end
	function command.write_bitmap_index()
		--: returns(OfGitRepack)
		return made({ "--write-bitmap-index" }, {})
	end
	function command.pack_kept_objects()
		--: returns(OfGitRepack)
		return made({ "--pack-kept-objects" }, {})
	end
	function command.keep_pack(value)
		--: is(value, String)
		--: returns(OfGitRepack)
		return made({ "--keep-pack=" .. words.checked_text(value) }, {  })
	end
	function command.unpack_unreachable(value)
		--: is(value, String)
		--: returns(OfGitRepack)
		return made({ "--unpack-unreachable=" .. words.checked_text(value) }, {  })
	end
	function command.keep_unreachable()
		--: returns(OfGitRepack)
		return made({ "--keep-unreachable" }, {})
	end
	function command.delta_islands()
		--: returns(OfGitRepack)
		return made({ "--delta-islands" }, {})
	end
	function command.geometric(value)
		--: is(value, String)
		--: returns(OfGitRepack)
		return made({ "--geometric=" .. words.checked_text(value) }, {  })
	end
	function command.write_midx(value)
		--: is(value, Optional(String))
		--: returns(OfGitRepack)
		if value then return made({ "--write-midx=" .. words.checked_text(value) }, {  }) end return made({ "--write-midx" }, {})
	end
	function command.name_hash_version(value)
		--: is(value, Number)
		--: returns(OfGitRepack)
		return made({ "--name-hash-version=" .. words.text_from_number(value) }, {  })
	end
	function command.path_walk()
		--: returns(OfGitRepack)
		return made({ "--path-walk" }, {})
	end
	M.repack = command
end

--: OfGitReplace = { is = "git replace", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitReplace, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitReplace)
		return { is = "git replace", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitReplace))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "replace" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitReplace)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitReplace)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitReplace)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfGitReplace)
		return made({ "--force" }, {})
	end
	function command.delete()
		--: returns(OfGitReplace)
		return made({ "--delete" }, {})
	end
	function command.edit(value)
		--: is(value, String)
		--: returns(OfGitReplace)
		return made({ "--edit", words.checked_text(value) }, {  })
	end
	function command.raw_()
		--: returns(OfGitReplace)
		return made({ "--raw" }, {})
	end
	function command.graft(values)
		--: is(values, List(String))
		--: returns(OfGitReplace)
		local list = { "--graft" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.convert_graft_file()
		--: returns(OfGitReplace)
		return made({ "--convert-graft-file" }, {})
	end
	function command.list(value)
		--: is(value, String)
		--: returns(OfGitReplace)
		return made({ "--list", words.checked_text(value) }, {  })
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfGitReplace)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	M.replace = command
end

--: OfGitRepo = { is = "git repo", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRepo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRepo)
		return { is = "git repo", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRepo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "repo" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRepo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRepo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRepo)
		return made({ words.checked_text(value) }, {})
	end
	function command.format(value)
		--: is(value, OneOf("lines", "nul"))
		--: returns(OfGitRepo)
		return made({ "--format" .. value }, {  })
	end
	function command.z()
		--: returns(OfGitRepo)
		return made({ "-z" }, {})
	end
	function command.all()
		--: returns(OfGitRepo)
		return made({ "--all" }, {})
	end
	function command.keys()
		--: returns(OfGitRepo)
		return made({ "--keys" }, {})
	end
	M.repo = command
end

--: OfGitRepoInfo = { is = "git repo info", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRepoInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRepoInfo)
		return { is = "git repo info", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRepoInfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "repo", "info" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRepoInfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRepoInfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRepoInfo)
		return made({ words.checked_text(value) }, {})
	end
	function command.format(value)
		--: is(value, OneOf("lines", "nul"))
		--: returns(OfGitRepoInfo)
		return made({ "--format" .. value }, {  })
	end
	function command.z()
		--: returns(OfGitRepoInfo)
		return made({ "-z" }, {})
	end
	function command.all()
		--: returns(OfGitRepoInfo)
		return made({ "--all" }, {})
	end
	function command.keys()
		--: returns(OfGitRepoInfo)
		return made({ "--keys" }, {})
	end
	M.repo_info = command
end

--: OfGitRepoStructure = { is = "git repo structure", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRepoStructure, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRepoStructure)
		return { is = "git repo structure", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRepoStructure))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "repo", "structure" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRepoStructure)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRepoStructure)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRepoStructure)
		return made({ words.checked_text(value) }, {})
	end
	function command.format(value)
		--: is(value, OneOf("table", "lines", "nul"))
		--: returns(OfGitRepoStructure)
		return made({ "--format" .. value }, {  })
	end
	function command.z()
		--: returns(OfGitRepoStructure)
		return made({ "-z" }, {})
	end
	M.repo_structure = command
end

--: OfGitRequestPull = { is = "git request-pull", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRequestPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRequestPull)
		return { is = "git request-pull", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRequestPull))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "request-pull" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRequestPull)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRequestPull)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRequestPull)
		return made({ words.checked_text(value) }, {})
	end
	function command.p()
		--: returns(OfGitRequestPull)
		return made({ "-p" }, {})
	end
	M.request_pull = command
end

--: OfGitRerere = { is = "git rerere", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRerere, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRerere)
		return { is = "git rerere", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRerere))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "rerere" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRerere)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRerere)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRerere)
		return made({ words.checked_text(value) }, {})
	end
	M.rerere = command
end

--: OfGitRerereClear = { is = "git rerere clear", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRerereClear, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRerereClear)
		return { is = "git rerere clear", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRerereClear))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "rerere", "clear" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRerereClear)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRerereClear)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRerereClear)
		return made({ words.checked_text(value) }, {})
	end
	M.rerere_clear = command
end

--: OfGitRerereDiff = { is = "git rerere diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRerereDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRerereDiff)
		return { is = "git rerere diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRerereDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "rerere", "diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRerereDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRerereDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRerereDiff)
		return made({ words.checked_text(value) }, {})
	end
	M.rerere_diff = command
end

--: OfGitRerereForget = { is = "git rerere forget", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRerereForget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRerereForget)
		return { is = "git rerere forget", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRerereForget))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "rerere", "forget" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRerereForget)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRerereForget)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRerereForget)
		return made({ words.checked_text(value) }, {})
	end
	M.rerere_forget = command
end

--: OfGitRerereGc = { is = "git rerere gc", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRerereGc, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRerereGc)
		return { is = "git rerere gc", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRerereGc))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "rerere", "gc" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRerereGc)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRerereGc)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRerereGc)
		return made({ words.checked_text(value) }, {})
	end
	M.rerere_gc = command
end

--: OfGitRerereRemaining = { is = "git rerere remaining", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRerereRemaining, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRerereRemaining)
		return { is = "git rerere remaining", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRerereRemaining))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "rerere", "remaining" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRerereRemaining)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRerereRemaining)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRerereRemaining)
		return made({ words.checked_text(value) }, {})
	end
	M.rerere_remaining = command
end

--: OfGitRerereStatus = { is = "git rerere status", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRerereStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRerereStatus)
		return { is = "git rerere status", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRerereStatus))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "rerere", "status" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRerereStatus)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRerereStatus)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRerereStatus)
		return made({ words.checked_text(value) }, {})
	end
	M.rerere_status = command
end

--: OfGitReset = { is = "git reset", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitReset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitReset)
		return { is = "git reset", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitReset))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "reset" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitReset)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitReset)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitReset)
		return made({ words.checked_text(value) }, {})
	end
	function command.N()
		--: returns(OfGitReset)
		return made({ "-N" }, {})
	end
	function command.patch()
		--: returns(OfGitReset)
		return made({ "--patch" }, {})
	end
	function command.p()
		--: returns(OfGitReset)
		return made({ "-p" }, {})
	end
	function command.mixed()
		--: returns(OfGitReset)
		return made({ "--mixed" }, {})
	end
	function command.soft()
		--: returns(OfGitReset)
		return made({ "--soft" }, {})
	end
	function command.hard()
		--: returns(OfGitReset)
		return made({ "--hard" }, {})
	end
	function command.merge()
		--: returns(OfGitReset)
		return made({ "--merge" }, {})
	end
	function command.keep()
		--: returns(OfGitReset)
		return made({ "--keep" }, {})
	end
	function command.recurse_submodules()
		--: returns(OfGitReset)
		return made({ "--recurse-submodules" }, {})
	end
	function command.no_recurse_submodules()
		--: returns(OfGitReset)
		return made({ "--no-recurse-submodules" }, {})
	end
	function command.quiet()
		--: returns(OfGitReset)
		return made({ "--quiet" }, {})
	end
	function command.refresh()
		--: returns(OfGitReset)
		return made({ "--refresh" }, {})
	end
	function command.no_refresh()
		--: returns(OfGitReset)
		return made({ "--no-refresh" }, {})
	end
	function command.pathspec_from_file(value)
		--: is(value, Place)
		--: returns(OfGitReset)
		return made({ "--pathspec-from-file=" .. value.path }, { value })
	end
	function command.pathspec_file_nul()
		--: returns(OfGitReset)
		return made({ "--pathspec-file-nul" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfGitReset)
		return made({ "--unified=" .. words.text_from_number(value) }, {  })
	end
	function command.inter_hunk_context(value)
		--: is(value, Number)
		--: returns(OfGitReset)
		return made({ "--inter-hunk-context=" .. words.text_from_number(value) }, {  })
	end
	M.reset = command
end

--: OfGitRestore = { is = "git restore", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRestore, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRestore)
		return { is = "git restore", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRestore))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "restore" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRestore)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRestore)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRestore)
		return made({ words.checked_text(value) }, {})
	end
	function command.source(value)
		--: is(value, String)
		--: returns(OfGitRestore)
		return made({ "--source=" .. words.checked_text(value) }, {  })
	end
	function command.staged()
		--: returns(OfGitRestore)
		return made({ "--staged" }, {})
	end
	function command.worktree()
		--: returns(OfGitRestore)
		return made({ "--worktree" }, {})
	end
	function command.patch()
		--: returns(OfGitRestore)
		return made({ "--patch" }, {})
	end
	function command.source_(value)
		--: is(value, String)
		--: returns(OfGitRestore)
		return made({ "--source=" .. words.checked_text(value) }, {  })
	end
	function command.patch_()
		--: returns(OfGitRestore)
		return made({ "--patch" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfGitRestore)
		return made({ "--unified=" .. words.text_from_number(value) }, {  })
	end
	function command.inter_hunk_context(value)
		--: is(value, Number)
		--: returns(OfGitRestore)
		return made({ "--inter-hunk-context=" .. words.text_from_number(value) }, {  })
	end
	function command.worktree_()
		--: returns(OfGitRestore)
		return made({ "--worktree" }, {})
	end
	function command.staged_()
		--: returns(OfGitRestore)
		return made({ "--staged" }, {})
	end
	function command.quiet()
		--: returns(OfGitRestore)
		return made({ "--quiet" }, {})
	end
	function command.progress()
		--: returns(OfGitRestore)
		return made({ "--progress" }, {})
	end
	function command.no_progress()
		--: returns(OfGitRestore)
		return made({ "--no-progress" }, {})
	end
	function command.ours()
		--: returns(OfGitRestore)
		return made({ "--ours" }, {})
	end
	function command.theirs()
		--: returns(OfGitRestore)
		return made({ "--theirs" }, {})
	end
	function command.merge()
		--: returns(OfGitRestore)
		return made({ "--merge" }, {})
	end
	function command.conflict(value)
		--: is(value, String)
		--: returns(OfGitRestore)
		return made({ "--conflict=" .. words.checked_text(value) }, {  })
	end
	function command.ignore_unmerged()
		--: returns(OfGitRestore)
		return made({ "--ignore-unmerged" }, {})
	end
	function command.ignore_skip_worktree_bits()
		--: returns(OfGitRestore)
		return made({ "--ignore-skip-worktree-bits" }, {})
	end
	function command.recurse_submodules()
		--: returns(OfGitRestore)
		return made({ "--recurse-submodules" }, {})
	end
	function command.no_recurse_submodules()
		--: returns(OfGitRestore)
		return made({ "--no-recurse-submodules" }, {})
	end
	function command.overlay()
		--: returns(OfGitRestore)
		return made({ "--overlay" }, {})
	end
	function command.no_overlay()
		--: returns(OfGitRestore)
		return made({ "--no-overlay" }, {})
	end
	function command.pathspec_from_file(value)
		--: is(value, Place)
		--: returns(OfGitRestore)
		return made({ "--pathspec-from-file=" .. value.path }, { value })
	end
	function command.pathspec_file_nul()
		--: returns(OfGitRestore)
		return made({ "--pathspec-file-nul" }, {})
	end
	M.restore = command
end

--: OfGitRevList = { is = "git rev-list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRevList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRevList)
		return { is = "git rev-list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRevList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "rev-list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRevList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ words.checked_text(value) }, {})
	end
	function command.max_count(value)
		--: is(value, Number)
		--: returns(OfGitRevList)
		return made({ "--max-count=" .. words.text_from_number(value) }, {  })
	end
	function command.max_count_oldest(value)
		--: is(value, Number)
		--: returns(OfGitRevList)
		return made({ "--max-count-oldest=" .. words.text_from_number(value) }, {  })
	end
	function command.skip(value)
		--: is(value, Number)
		--: returns(OfGitRevList)
		return made({ "--skip=" .. words.text_from_number(value) }, {  })
	end
	function command.since(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--since=" .. words.checked_text(value) }, {  })
	end
	function command.after(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--after=" .. words.checked_text(value) }, {  })
	end
	function command.since_as_filter(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--since-as-filter=" .. words.checked_text(value) }, {  })
	end
	function command.until_(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--until=" .. words.checked_text(value) }, {  })
	end
	function command.before(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--before=" .. words.checked_text(value) }, {  })
	end
	function command.max_age(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--max-age=" .. words.checked_text(value) }, {  })
	end
	function command.min_age(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--min-age=" .. words.checked_text(value) }, {  })
	end
	function command.author(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--author=" .. words.checked_text(value) }, {  })
	end
	function command.committer(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--committer=" .. words.checked_text(value) }, {  })
	end
	function command.grep_reflog(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--grep-reflog=" .. words.checked_text(value) }, {  })
	end
	function command.grep(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--grep=" .. words.checked_text(value) }, {  })
	end
	function command.all_match()
		--: returns(OfGitRevList)
		return made({ "--all-match" }, {})
	end
	function command.invert_grep()
		--: returns(OfGitRevList)
		return made({ "--invert-grep" }, {})
	end
	function command.regexp_ignore_case()
		--: returns(OfGitRevList)
		return made({ "--regexp-ignore-case" }, {})
	end
	function command.basic_regexp()
		--: returns(OfGitRevList)
		return made({ "--basic-regexp" }, {})
	end
	function command.extended_regexp()
		--: returns(OfGitRevList)
		return made({ "--extended-regexp" }, {})
	end
	function command.fixed_strings()
		--: returns(OfGitRevList)
		return made({ "--fixed-strings" }, {})
	end
	function command.perl_regexp()
		--: returns(OfGitRevList)
		return made({ "--perl-regexp" }, {})
	end
	function command.remove_empty()
		--: returns(OfGitRevList)
		return made({ "--remove-empty" }, {})
	end
	function command.merges()
		--: returns(OfGitRevList)
		return made({ "--merges" }, {})
	end
	function command.no_merges()
		--: returns(OfGitRevList)
		return made({ "--no-merges" }, {})
	end
	function command.min_parents(value)
		--: is(value, Number)
		--: returns(OfGitRevList)
		return made({ "--min-parents=" .. words.text_from_number(value) }, {  })
	end
	function command.max_parents(value)
		--: is(value, Number)
		--: returns(OfGitRevList)
		return made({ "--max-parents=" .. words.text_from_number(value) }, {  })
	end
	function command.no_min_parents()
		--: returns(OfGitRevList)
		return made({ "--no-min-parents" }, {})
	end
	function command.no_max_parents()
		--: returns(OfGitRevList)
		return made({ "--no-max-parents" }, {})
	end
	function command.first_parent()
		--: returns(OfGitRevList)
		return made({ "--first-parent" }, {})
	end
	function command.exclude_first_parent_only()
		--: returns(OfGitRevList)
		return made({ "--exclude-first-parent-only" }, {})
	end
	function command.maximal_only()
		--: returns(OfGitRevList)
		return made({ "--maximal-only" }, {})
	end
	function command.not_()
		--: returns(OfGitRevList)
		return made({ "--not" }, {})
	end
	function command.all()
		--: returns(OfGitRevList)
		return made({ "--all" }, {})
	end
	function command.branches(value)
		--: is(value, Optional(String))
		--: returns(OfGitRevList)
		if value then return made({ "--branches=" .. words.checked_text(value) }, {  }) end return made({ "--branches" }, {})
	end
	function command.tags(value)
		--: is(value, Optional(String))
		--: returns(OfGitRevList)
		if value then return made({ "--tags=" .. words.checked_text(value) }, {  }) end return made({ "--tags" }, {})
	end
	function command.remotes(value)
		--: is(value, Optional(String))
		--: returns(OfGitRevList)
		if value then return made({ "--remotes=" .. words.checked_text(value) }, {  }) end return made({ "--remotes" }, {})
	end
	function command.glob(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--glob=" .. words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--exclude=" .. words.checked_text(value) }, {  })
	end
	function command.exclude_hidden(value)
		--: is(value, OneOf("fetch", "receive", "uploadpack"))
		--: returns(OfGitRevList)
		return made({ "--exclude-hidden=" .. value }, {  })
	end
	function command.reflog()
		--: returns(OfGitRevList)
		return made({ "--reflog" }, {})
	end
	function command.alternate_refs()
		--: returns(OfGitRevList)
		return made({ "--alternate-refs" }, {})
	end
	function command.single_worktree()
		--: returns(OfGitRevList)
		return made({ "--single-worktree" }, {})
	end
	function command.ignore_missing()
		--: returns(OfGitRevList)
		return made({ "--ignore-missing" }, {})
	end
	function command.stdin()
		--: returns(OfGitRevList)
		return made({ "--stdin" }, {})
	end
	function command.quiet()
		--: returns(OfGitRevList)
		return made({ "--quiet" }, {})
	end
	function command.disk_usage()
		--: returns(OfGitRevList)
		return made({ "--disk-usage" }, {})
	end
	function command.disk_usage_(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--disk-usage=" .. words.checked_text(value) }, {  })
	end
	function command.cherry_mark()
		--: returns(OfGitRevList)
		return made({ "--cherry-mark" }, {})
	end
	function command.cherry_pick()
		--: returns(OfGitRevList)
		return made({ "--cherry-pick" }, {})
	end
	function command.left_only()
		--: returns(OfGitRevList)
		return made({ "--left-only" }, {})
	end
	function command.right_only()
		--: returns(OfGitRevList)
		return made({ "--right-only" }, {})
	end
	function command.cherry()
		--: returns(OfGitRevList)
		return made({ "--cherry" }, {})
	end
	function command.walk_reflogs()
		--: returns(OfGitRevList)
		return made({ "--walk-reflogs" }, {})
	end
	function command.merge()
		--: returns(OfGitRevList)
		return made({ "--merge" }, {})
	end
	function command.boundary()
		--: returns(OfGitRevList)
		return made({ "--boundary" }, {})
	end
	function command.use_bitmap_index()
		--: returns(OfGitRevList)
		return made({ "--use-bitmap-index" }, {})
	end
	function command.progress(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--progress=" .. words.checked_text(value) }, {  })
	end
	function command.z()
		--: returns(OfGitRevList)
		return made({ "-z" }, {})
	end
	function command.simplify_by_decoration()
		--: returns(OfGitRevList)
		return made({ "--simplify-by-decoration" }, {})
	end
	function command.show_pulls()
		--: returns(OfGitRevList)
		return made({ "--show-pulls" }, {})
	end
	function command.full_history()
		--: returns(OfGitRevList)
		return made({ "--full-history" }, {})
	end
	function command.dense()
		--: returns(OfGitRevList)
		return made({ "--dense" }, {})
	end
	function command.sparse()
		--: returns(OfGitRevList)
		return made({ "--sparse" }, {})
	end
	function command.simplify_merges()
		--: returns(OfGitRevList)
		return made({ "--simplify-merges" }, {})
	end
	function command.ancestry_path(value)
		--: is(value, Optional(String))
		--: returns(OfGitRevList)
		if value then return made({ "--ancestry-path=" .. words.checked_text(value) }, {  }) end return made({ "--ancestry-path" }, {})
	end
	function command.bisect()
		--: returns(OfGitRevList)
		return made({ "--bisect" }, {})
	end
	function command.bisect_vars()
		--: returns(OfGitRevList)
		return made({ "--bisect-vars" }, {})
	end
	function command.bisect_all()
		--: returns(OfGitRevList)
		return made({ "--bisect-all" }, {})
	end
	function command.date_order()
		--: returns(OfGitRevList)
		return made({ "--date-order" }, {})
	end
	function command.author_date_order()
		--: returns(OfGitRevList)
		return made({ "--author-date-order" }, {})
	end
	function command.topo_order()
		--: returns(OfGitRevList)
		return made({ "--topo-order" }, {})
	end
	function command.reverse()
		--: returns(OfGitRevList)
		return made({ "--reverse" }, {})
	end
	function command.objects()
		--: returns(OfGitRevList)
		return made({ "--objects" }, {})
	end
	function command.in_commit_order()
		--: returns(OfGitRevList)
		return made({ "--in-commit-order" }, {})
	end
	function command.objects_edge()
		--: returns(OfGitRevList)
		return made({ "--objects-edge" }, {})
	end
	function command.objects_edge_aggressive()
		--: returns(OfGitRevList)
		return made({ "--objects-edge-aggressive" }, {})
	end
	function command.indexed_objects()
		--: returns(OfGitRevList)
		return made({ "--indexed-objects" }, {})
	end
	function command.unpacked()
		--: returns(OfGitRevList)
		return made({ "--unpacked" }, {})
	end
	function command.object_names()
		--: returns(OfGitRevList)
		return made({ "--object-names" }, {})
	end
	function command.no_object_names()
		--: returns(OfGitRevList)
		return made({ "--no-object-names" }, {})
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--filter=" .. words.checked_text(value) }, {  })
	end
	function command.no_filter()
		--: returns(OfGitRevList)
		return made({ "--no-filter" }, {})
	end
	function command.filter_provided_objects()
		--: returns(OfGitRevList)
		return made({ "--filter-provided-objects" }, {})
	end
	function command.filter_print_omitted()
		--: returns(OfGitRevList)
		return made({ "--filter-print-omitted" }, {})
	end
	function command.missing(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--missing=" .. words.checked_text(value) }, {  })
	end
	function command.missing_only()
		--: returns(OfGitRevList)
		return made({ "--missing-only" }, {})
	end
	function command.exclude_promisor_objects()
		--: returns(OfGitRevList)
		return made({ "--exclude-promisor-objects" }, {})
	end
	function command.no_walk(value)
		--: is(value, Optional(OneOf("sorted", "unsorted")))
		--: returns(OfGitRevList)
		if value then return made({ "--no-walk=" .. value }, {  }) end return made({ "--no-walk" }, {})
	end
	function command.do_walk()
		--: returns(OfGitRevList)
		return made({ "--do-walk" }, {})
	end
	function command.pretty(value)
		--: is(value, Optional(String))
		--: returns(OfGitRevList)
		if value then return made({ "--pretty=" .. words.checked_text(value) }, {  }) end return made({ "--pretty" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command.abbrev_commit()
		--: returns(OfGitRevList)
		return made({ "--abbrev-commit" }, {})
	end
	function command.no_abbrev_commit()
		--: returns(OfGitRevList)
		return made({ "--no-abbrev-commit" }, {})
	end
	function command.oneline()
		--: returns(OfGitRevList)
		return made({ "--oneline" }, {})
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--encoding=" .. words.checked_text(value) }, {  })
	end
	function command.expand_tabs(value)
		--: is(value, Number)
		--: returns(OfGitRevList)
		return made({ "--expand-tabs=" .. words.text_from_number(value) }, {  })
	end
	function command.expand_tabs_()
		--: returns(OfGitRevList)
		return made({ "--expand-tabs" }, {})
	end
	function command.no_expand_tabs()
		--: returns(OfGitRevList)
		return made({ "--no-expand-tabs" }, {})
	end
	function command.show_signature()
		--: returns(OfGitRevList)
		return made({ "--show-signature" }, {})
	end
	function command.relative_date()
		--: returns(OfGitRevList)
		return made({ "--relative-date" }, {})
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfGitRevList)
		return made({ "--date=" .. words.checked_text(value) }, {  })
	end
	function command.header()
		--: returns(OfGitRevList)
		return made({ "--header" }, {})
	end
	function command.no_commit_header()
		--: returns(OfGitRevList)
		return made({ "--no-commit-header" }, {})
	end
	function command.commit_header()
		--: returns(OfGitRevList)
		return made({ "--commit-header" }, {})
	end
	function command.parents()
		--: returns(OfGitRevList)
		return made({ "--parents" }, {})
	end
	function command.children()
		--: returns(OfGitRevList)
		return made({ "--children" }, {})
	end
	function command.timestamp()
		--: returns(OfGitRevList)
		return made({ "--timestamp" }, {})
	end
	function command.left_right()
		--: returns(OfGitRevList)
		return made({ "--left-right" }, {})
	end
	function command.graph()
		--: returns(OfGitRevList)
		return made({ "--graph" }, {})
	end
	function command.show_linear_break(value)
		--: is(value, Optional(String))
		--: returns(OfGitRevList)
		if value then return made({ "--show-linear-break=" .. words.checked_text(value) }, {  }) end return made({ "--show-linear-break" }, {})
	end
	function command.graph_lane_limit(value)
		--: is(value, Number)
		--: returns(OfGitRevList)
		return made({ "--graph-lane-limit=" .. words.text_from_number(value) }, {  })
	end
	function command.no_graph_indent()
		--: returns(OfGitRevList)
		return made({ "--no-graph-indent" }, {})
	end
	function command.graph_indent()
		--: returns(OfGitRevList)
		return made({ "--graph-indent" }, {})
	end
	function command.count()
		--: returns(OfGitRevList)
		return made({ "--count" }, {})
	end
	M.rev_list = command
end

--: OfGitRevParse = { is = "git rev-parse", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRevParse, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRevParse)
		return { is = "git rev-parse", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRevParse))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "rev-parse" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRevParse)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRevParse)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRevParse)
		return made({ words.checked_text(value) }, {})
	end
	function command.parseopt()
		--: returns(OfGitRevParse)
		return made({ "--parseopt" }, {})
	end
	function command.sq_quote()
		--: returns(OfGitRevParse)
		return made({ "--sq-quote" }, {})
	end
	function command.keep_dashdash()
		--: returns(OfGitRevParse)
		return made({ "--keep-dashdash" }, {})
	end
	function command.stop_at_non_option()
		--: returns(OfGitRevParse)
		return made({ "--stop-at-non-option" }, {})
	end
	function command.stuck_long()
		--: returns(OfGitRevParse)
		return made({ "--stuck-long" }, {})
	end
	function command.revs_only()
		--: returns(OfGitRevParse)
		return made({ "--revs-only" }, {})
	end
	function command.no_revs()
		--: returns(OfGitRevParse)
		return made({ "--no-revs" }, {})
	end
	function command.flags()
		--: returns(OfGitRevParse)
		return made({ "--flags" }, {})
	end
	function command.no_flags()
		--: returns(OfGitRevParse)
		return made({ "--no-flags" }, {})
	end
	function command.default(value)
		--: is(value, String)
		--: returns(OfGitRevParse)
		return made({ "--default", words.checked_text(value) }, {  })
	end
	function command.prefix(value)
		--: is(value, String)
		--: returns(OfGitRevParse)
		return made({ "--prefix", words.checked_text(value) }, {  })
	end
	function command.verify()
		--: returns(OfGitRevParse)
		return made({ "--verify" }, {})
	end
	function command.quiet()
		--: returns(OfGitRevParse)
		return made({ "--quiet" }, {})
	end
	function command.sq()
		--: returns(OfGitRevParse)
		return made({ "--sq" }, {})
	end
	function command.short(value)
		--: is(value, Optional(String))
		--: returns(OfGitRevParse)
		if value then return made({ "--short=" .. words.checked_text(value) }, {  }) end return made({ "--short" }, {})
	end
	function command.not_()
		--: returns(OfGitRevParse)
		return made({ "--not" }, {})
	end
	function command.abbrev_ref(value)
		--: is(value, Optional(OneOf("strict", "loose")))
		--: returns(OfGitRevParse)
		if value then return made({ "--abbrev-ref=" .. value }, {  }) end return made({ "--abbrev-ref" }, {})
	end
	function command.symbolic()
		--: returns(OfGitRevParse)
		return made({ "--symbolic" }, {})
	end
	function command.symbolic_full_name()
		--: returns(OfGitRevParse)
		return made({ "--symbolic-full-name" }, {})
	end
	function command.output_object_format(value)
		--: is(value, OneOf("sha1", "sha256", "storage"))
		--: returns(OfGitRevParse)
		return made({ "--output-object-format=" .. value }, {  })
	end
	function command.all()
		--: returns(OfGitRevParse)
		return made({ "--all" }, {})
	end
	function command.branches(value)
		--: is(value, Optional(String))
		--: returns(OfGitRevParse)
		if value then return made({ "--branches=" .. words.checked_text(value) }, {  }) end return made({ "--branches" }, {})
	end
	function command.tags(value)
		--: is(value, Optional(String))
		--: returns(OfGitRevParse)
		if value then return made({ "--tags=" .. words.checked_text(value) }, {  }) end return made({ "--tags" }, {})
	end
	function command.remotes(value)
		--: is(value, Optional(String))
		--: returns(OfGitRevParse)
		if value then return made({ "--remotes=" .. words.checked_text(value) }, {  }) end return made({ "--remotes" }, {})
	end
	function command.glob(value)
		--: is(value, String)
		--: returns(OfGitRevParse)
		return made({ "--glob=" .. words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfGitRevParse)
		return made({ "--exclude=" .. words.checked_text(value) }, {  })
	end
	function command.exclude_hidden(value)
		--: is(value, OneOf("fetch", "receive", "uploadpack"))
		--: returns(OfGitRevParse)
		return made({ "--exclude-hidden=" .. value }, {  })
	end
	function command.disambiguate(value)
		--: is(value, String)
		--: returns(OfGitRevParse)
		return made({ "--disambiguate=" .. words.checked_text(value) }, {  })
	end
	function command.local_env_vars()
		--: returns(OfGitRevParse)
		return made({ "--local-env-vars" }, {})
	end
	function command.path_format(value)
		--: is(value, OneOf("absolute", "relative"))
		--: returns(OfGitRevParse)
		return made({ "--path-format=" .. value }, {  })
	end
	function command.git_dir()
		--: returns(OfGitRevParse)
		return made({ "--git-dir" }, {})
	end
	function command.git_common_dir()
		--: returns(OfGitRevParse)
		return made({ "--git-common-dir" }, {})
	end
	function command.resolve_git_dir(value)
		--: is(value, Place)
		--: returns(OfGitRevParse)
		return made({ "--resolve-git-dir", value.path }, { value })
	end
	function command.git_path(value)
		--: is(value, Place)
		--: returns(OfGitRevParse)
		return made({ "--git-path", value.path }, { value })
	end
	function command.show_toplevel()
		--: returns(OfGitRevParse)
		return made({ "--show-toplevel" }, {})
	end
	function command.show_superproject_working_tree()
		--: returns(OfGitRevParse)
		return made({ "--show-superproject-working-tree" }, {})
	end
	function command.shared_index_path()
		--: returns(OfGitRevParse)
		return made({ "--shared-index-path" }, {})
	end
	function command.absolute_git_dir()
		--: returns(OfGitRevParse)
		return made({ "--absolute-git-dir" }, {})
	end
	function command.is_inside_git_dir()
		--: returns(OfGitRevParse)
		return made({ "--is-inside-git-dir" }, {})
	end
	function command.is_inside_work_tree()
		--: returns(OfGitRevParse)
		return made({ "--is-inside-work-tree" }, {})
	end
	function command.is_bare_repository()
		--: returns(OfGitRevParse)
		return made({ "--is-bare-repository" }, {})
	end
	function command.is_shallow_repository()
		--: returns(OfGitRevParse)
		return made({ "--is-shallow-repository" }, {})
	end
	function command.show_cdup()
		--: returns(OfGitRevParse)
		return made({ "--show-cdup" }, {})
	end
	function command.show_prefix()
		--: returns(OfGitRevParse)
		return made({ "--show-prefix" }, {})
	end
	function command.show_object_format(value)
		--: is(value, Optional(OneOf("storage", "input", "output", "compat")))
		--: returns(OfGitRevParse)
		if value then return made({ "--show-object-format=" .. value }, {  }) end return made({ "--show-object-format" }, {})
	end
	function command.show_ref_format()
		--: returns(OfGitRevParse)
		return made({ "--show-ref-format" }, {})
	end
	function command.since(value)
		--: is(value, String)
		--: returns(OfGitRevParse)
		return made({ "--since=" .. words.checked_text(value) }, {  })
	end
	function command.after(value)
		--: is(value, String)
		--: returns(OfGitRevParse)
		return made({ "--after=" .. words.checked_text(value) }, {  })
	end
	function command.until_(value)
		--: is(value, String)
		--: returns(OfGitRevParse)
		return made({ "--until=" .. words.checked_text(value) }, {  })
	end
	function command.before(value)
		--: is(value, String)
		--: returns(OfGitRevParse)
		return made({ "--before=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfGitRevParse)
		return made({ "--help" }, {})
	end
	function command.foo()
		--: returns(OfGitRevParse)
		return made({ "--foo" }, {})
	end
	function command.no_foo()
		--: returns(OfGitRevParse)
		return made({ "--no-foo" }, {})
	end
	function command.bar(value)
		--: is(value, String)
		--: returns(OfGitRevParse)
		return made({ "--bar", words.checked_text(value) }, {  })
	end
	function command.no_bar()
		--: returns(OfGitRevParse)
		return made({ "--no-bar" }, {})
	end
	function command.baz(value)
		--: is(value, String)
		--: returns(OfGitRevParse)
		return made({ "--baz", words.checked_text(value) }, {  })
	end
	function command.no_baz()
		--: returns(OfGitRevParse)
		return made({ "--no-baz" }, {})
	end
	function command.qux(value)
		--: is(value, Optional(Place))
		--: returns(OfGitRevParse)
		if value then return made({ "--qux=" .. value.path }, { value }) end return made({ "--qux" }, {})
	end
	function command.no_qux()
		--: returns(OfGitRevParse)
		return made({ "--no-qux" }, {})
	end
	function command.C(value)
		--: is(value, Optional(String))
		--: returns(OfGitRevParse)
		if value then return made({ "-C" .. words.checked_text(value) }, {  }) end return made({ "-C" }, {})
	end
	M.rev_parse = command
end

--: OfGitRevert = { is = "git revert", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRevert)
		return { is = "git revert", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRevert))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "revert" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRevert)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRevert)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRevert)
		return made({ words.checked_text(value) }, {})
	end
	function command.edit()
		--: returns(OfGitRevert)
		return made({ "--edit" }, {})
	end
	function command.mainline(value)
		--: is(value, Number)
		--: returns(OfGitRevert)
		return made({ "--mainline", words.text_from_number(value) }, {  })
	end
	function command.no_edit()
		--: returns(OfGitRevert)
		return made({ "--no-edit" }, {})
	end
	function command.cleanup(value)
		--: is(value, String)
		--: returns(OfGitRevert)
		return made({ "--cleanup=" .. words.checked_text(value) }, {  })
	end
	function command.no_commit()
		--: returns(OfGitRevert)
		return made({ "--no-commit" }, {})
	end
	function command.gpg_sign(value)
		--: is(value, Optional(String))
		--: returns(OfGitRevert)
		if value then return made({ "--gpg-sign=" .. words.checked_text(value) }, {  }) end return made({ "--gpg-sign" }, {})
	end
	function command.no_gpg_sign()
		--: returns(OfGitRevert)
		return made({ "--no-gpg-sign" }, {})
	end
	function command.signoff()
		--: returns(OfGitRevert)
		return made({ "--signoff" }, {})
	end
	function command.strategy(value)
		--: is(value, String)
		--: returns(OfGitRevert)
		return made({ "--strategy=" .. words.checked_text(value) }, {  })
	end
	function command.strategy_option(value)
		--: is(value, String)
		--: returns(OfGitRevert)
		return made({ "--strategy-option=" .. words.checked_text(value) }, {  })
	end
	function command.rerere_autoupdate()
		--: returns(OfGitRevert)
		return made({ "--rerere-autoupdate" }, {})
	end
	function command.no_rerere_autoupdate()
		--: returns(OfGitRevert)
		return made({ "--no-rerere-autoupdate" }, {})
	end
	function command.reference()
		--: returns(OfGitRevert)
		return made({ "--reference" }, {})
	end
	function command.continue()
		--: returns(OfGitRevert)
		return made({ "--continue" }, {})
	end
	function command.skip()
		--: returns(OfGitRevert)
		return made({ "--skip" }, {})
	end
	function command.quit()
		--: returns(OfGitRevert)
		return made({ "--quit" }, {})
	end
	function command.abort()
		--: returns(OfGitRevert)
		return made({ "--abort" }, {})
	end
	M.revert = command
end

--: OfGitRm = { is = "git rm", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitRm, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitRm)
		return { is = "git rm", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitRm))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "rm" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitRm)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitRm)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitRm)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfGitRm)
		return made({ "--force" }, {})
	end
	function command.force_()
		--: returns(OfGitRm)
		return made({ "--force" }, {})
	end
	function command.dry_run()
		--: returns(OfGitRm)
		return made({ "--dry-run" }, {})
	end
	function command.r()
		--: returns(OfGitRm)
		return made({ "-r" }, {})
	end
	function command.cached()
		--: returns(OfGitRm)
		return made({ "--cached" }, {})
	end
	function command.ignore_unmatch()
		--: returns(OfGitRm)
		return made({ "--ignore-unmatch" }, {})
	end
	function command.sparse()
		--: returns(OfGitRm)
		return made({ "--sparse" }, {})
	end
	function command.quiet()
		--: returns(OfGitRm)
		return made({ "--quiet" }, {})
	end
	function command.pathspec_from_file(value)
		--: is(value, Place)
		--: returns(OfGitRm)
		return made({ "--pathspec-from-file=" .. value.path }, { value })
	end
	function command.pathspec_file_nul()
		--: returns(OfGitRm)
		return made({ "--pathspec-file-nul" }, {})
	end
	M.rm = command
end

--: OfGitSendEmail = { is = "git send-email", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSendEmail, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSendEmail)
		return { is = "git send-email", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSendEmail))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "send-email" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSendEmail)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ words.checked_text(value) }, {})
	end
	function command.annotate()
		--: returns(OfGitSendEmail)
		return made({ "--annotate" }, {})
	end
	function command.bcc(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--bcc=" .. words.checked_text(value) }, {  })
	end
	function command.cc(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--cc=" .. words.checked_text(value) }, {  })
	end
	function command.compose()
		--: returns(OfGitSendEmail)
		return made({ "--compose" }, {})
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--from=" .. words.checked_text(value) }, {  })
	end
	function command.reply_to(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--reply-to=" .. words.checked_text(value) }, {  })
	end
	function command.in_reply_to(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--in-reply-to=" .. words.checked_text(value) }, {  })
	end
	function command.outlook_id_fix()
		--: returns(OfGitSendEmail)
		return made({ "--outlook-id-fix" }, {})
	end
	function command.no_outlook_id_fix()
		--: returns(OfGitSendEmail)
		return made({ "--no-outlook-id-fix" }, {})
	end
	function command.subject(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--subject=" .. words.checked_text(value) }, {  })
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--to=" .. words.checked_text(value) }, {  })
	end
	function command._8bit_encoding(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--8bit-encoding=" .. words.checked_text(value) }, {  })
	end
	function command.compose_encoding(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--compose-encoding=" .. words.checked_text(value) }, {  })
	end
	function command.transfer_encoding(value)
		--: is(value, OneOf("7bit", "8bit", "quoted-printable", "base64", "auto"))
		--: returns(OfGitSendEmail)
		return made({ "--transfer-encoding=" .. value }, {  })
	end
	function command.xmailer()
		--: returns(OfGitSendEmail)
		return made({ "--xmailer" }, {})
	end
	function command.no_xmailer()
		--: returns(OfGitSendEmail)
		return made({ "--no-xmailer" }, {})
	end
	function command.envelope_sender(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--envelope-sender=" .. words.checked_text(value) }, {  })
	end
	function command.sendmail_cmd(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--sendmail-cmd=" .. words.checked_text(value) }, {  })
	end
	function command.smtp_encryption(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--smtp-encryption=" .. words.checked_text(value) }, {  })
	end
	function command.smtp_domain(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--smtp-domain=" .. words.checked_text(value) }, {  })
	end
	function command.smtp_auth(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--smtp-auth=" .. words.checked_text(value) }, {  })
	end
	function command.smtp_pass(value)
		--: is(value, Optional(String))
		--: returns(OfGitSendEmail)
		if value then return made({ "--smtp-pass=" .. words.checked_text(value) }, {  }) end return made({ "--smtp-pass" }, {})
	end
	function command.no_smtp_auth()
		--: returns(OfGitSendEmail)
		return made({ "--no-smtp-auth" }, {})
	end
	function command.smtp_server(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--smtp-server=" .. words.checked_text(value) }, {  })
	end
	function command.smtp_server_port(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--smtp-server-port=" .. words.checked_text(value) }, {  })
	end
	function command.smtp_server_option(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--smtp-server-option=" .. words.checked_text(value) }, {  })
	end
	function command.smtp_ssl()
		--: returns(OfGitSendEmail)
		return made({ "--smtp-ssl" }, {})
	end
	function command.smtp_ssl_cert_path(value)
		--: is(value, Place)
		--: returns(OfGitSendEmail)
		return made({ "--smtp-ssl-cert-path", value.path }, { value })
	end
	function command.smtp_ssl_client_cert(value)
		--: is(value, Place)
		--: returns(OfGitSendEmail)
		return made({ "--smtp-ssl-client-cert", value.path }, { value })
	end
	function command.smtp_ssl_client_key(value)
		--: is(value, Place)
		--: returns(OfGitSendEmail)
		return made({ "--smtp-ssl-client-key", value.path }, { value })
	end
	function command.smtp_user(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--smtp-user=" .. words.checked_text(value) }, {  })
	end
	function command.smtp_debug(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--smtp-debug=" .. words.checked_text(value) }, {  })
	end
	function command.imap_sent_folder(value)
		--: is(value, Place)
		--: returns(OfGitSendEmail)
		return made({ "--imap-sent-folder=" .. value.path }, { value })
	end
	function command.use_imap_only()
		--: returns(OfGitSendEmail)
		return made({ "--use-imap-only" }, {})
	end
	function command.no_use_imap_only()
		--: returns(OfGitSendEmail)
		return made({ "--no-use-imap-only" }, {})
	end
	function command.batch_size(value)
		--: is(value, Number)
		--: returns(OfGitSendEmail)
		return made({ "--batch-size=" .. words.text_from_number(value) }, {  })
	end
	function command.relogin_delay(value)
		--: is(value, Number)
		--: returns(OfGitSendEmail)
		return made({ "--relogin-delay=" .. words.text_from_number(value) }, {  })
	end
	function command.no_to()
		--: returns(OfGitSendEmail)
		return made({ "--no-to" }, {})
	end
	function command.no_cc()
		--: returns(OfGitSendEmail)
		return made({ "--no-cc" }, {})
	end
	function command.no_bcc()
		--: returns(OfGitSendEmail)
		return made({ "--no-bcc" }, {})
	end
	function command.no_identity()
		--: returns(OfGitSendEmail)
		return made({ "--no-identity" }, {})
	end
	function command.to_cmd(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--to-cmd=" .. words.checked_text(value) }, {  })
	end
	function command.cc_cmd(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--cc-cmd=" .. words.checked_text(value) }, {  })
	end
	function command.header_cmd(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--header-cmd=" .. words.checked_text(value) }, {  })
	end
	function command.no_header_cmd()
		--: returns(OfGitSendEmail)
		return made({ "--no-header-cmd" }, {})
	end
	function command.chain_reply_to()
		--: returns(OfGitSendEmail)
		return made({ "--chain-reply-to" }, {})
	end
	function command.no_chain_reply_to()
		--: returns(OfGitSendEmail)
		return made({ "--no-chain-reply-to" }, {})
	end
	function command.identity(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--identity=" .. words.checked_text(value) }, {  })
	end
	function command.signed_off_by_cc()
		--: returns(OfGitSendEmail)
		return made({ "--signed-off-by-cc" }, {})
	end
	function command.no_signed_off_by_cc()
		--: returns(OfGitSendEmail)
		return made({ "--no-signed-off-by-cc" }, {})
	end
	function command.cc_cover()
		--: returns(OfGitSendEmail)
		return made({ "--cc-cover" }, {})
	end
	function command.no_cc_cover()
		--: returns(OfGitSendEmail)
		return made({ "--no-cc-cover" }, {})
	end
	function command.to_cover()
		--: returns(OfGitSendEmail)
		return made({ "--to-cover" }, {})
	end
	function command.no_to_cover()
		--: returns(OfGitSendEmail)
		return made({ "--no-to-cover" }, {})
	end
	function command.suppress_cc(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--suppress-cc=" .. words.checked_text(value) }, {  })
	end
	function command.suppress_from()
		--: returns(OfGitSendEmail)
		return made({ "--suppress-from" }, {})
	end
	function command.no_suppress_from()
		--: returns(OfGitSendEmail)
		return made({ "--no-suppress-from" }, {})
	end
	function command.thread()
		--: returns(OfGitSendEmail)
		return made({ "--thread" }, {})
	end
	function command.no_thread()
		--: returns(OfGitSendEmail)
		return made({ "--no-thread" }, {})
	end
	function command.mailmap()
		--: returns(OfGitSendEmail)
		return made({ "--mailmap" }, {})
	end
	function command.no_mailmap()
		--: returns(OfGitSendEmail)
		return made({ "--no-mailmap" }, {})
	end
	function command.confirm(value)
		--: is(value, String)
		--: returns(OfGitSendEmail)
		return made({ "--confirm=" .. words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfGitSendEmail)
		return made({ "--dry-run" }, {})
	end
	function command.format_patch()
		--: returns(OfGitSendEmail)
		return made({ "--format-patch" }, {})
	end
	function command.no_format_patch()
		--: returns(OfGitSendEmail)
		return made({ "--no-format-patch" }, {})
	end
	function command.quiet()
		--: returns(OfGitSendEmail)
		return made({ "--quiet" }, {})
	end
	function command.validate()
		--: returns(OfGitSendEmail)
		return made({ "--validate" }, {})
	end
	function command.no_validate()
		--: returns(OfGitSendEmail)
		return made({ "--no-validate" }, {})
	end
	function command.force()
		--: returns(OfGitSendEmail)
		return made({ "--force" }, {})
	end
	function command.dump_aliases()
		--: returns(OfGitSendEmail)
		return made({ "--dump-aliases" }, {})
	end
	function command.translate_aliases()
		--: returns(OfGitSendEmail)
		return made({ "--translate-aliases" }, {})
	end
	M.send_email = command
end

--: OfGitSendPack = { is = "git send-pack", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSendPack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSendPack)
		return { is = "git send-pack", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSendPack))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "send-pack" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSendPack)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSendPack)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSendPack)
		return made({ words.checked_text(value) }, {})
	end
	function command.mirror()
		--: returns(OfGitSendPack)
		return made({ "--mirror" }, {})
	end
	function command.receive_pack(value)
		--: is(value, String)
		--: returns(OfGitSendPack)
		return made({ "--receive-pack=" .. words.checked_text(value) }, {  })
	end
	function command.exec(value)
		--: is(value, String)
		--: returns(OfGitSendPack)
		return made({ "--exec=" .. words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfGitSendPack)
		return made({ "--all" }, {})
	end
	function command.stdin()
		--: returns(OfGitSendPack)
		return made({ "--stdin" }, {})
	end
	function command.dry_run()
		--: returns(OfGitSendPack)
		return made({ "--dry-run" }, {})
	end
	function command.force()
		--: returns(OfGitSendPack)
		return made({ "--force" }, {})
	end
	function command.verbose()
		--: returns(OfGitSendPack)
		return made({ "--verbose" }, {})
	end
	function command.thin()
		--: returns(OfGitSendPack)
		return made({ "--thin" }, {})
	end
	function command.atomic()
		--: returns(OfGitSendPack)
		return made({ "--atomic" }, {})
	end
	function command.signed()
		--: returns(OfGitSendPack)
		return made({ "--signed" }, {})
	end
	function command.no_signed()
		--: returns(OfGitSendPack)
		return made({ "--no-signed" }, {})
	end
	function command.signed_(value)
		--: is(value, OneOf("true", "false", "if-asked"))
		--: returns(OfGitSendPack)
		return made({ "--signed=" .. value }, {  })
	end
	function command.push_option(value)
		--: is(value, String)
		--: returns(OfGitSendPack)
		return made({ "--push-option=" .. words.checked_text(value) }, {  })
	end
	M.send_pack = command
end

--: OfGitShortlog = { is = "git shortlog", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitShortlog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitShortlog)
		return { is = "git shortlog", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitShortlog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "shortlog" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitShortlog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ words.checked_text(value) }, {})
	end
	function command.pretty(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ "--pretty=" .. words.checked_text(value) }, {  })
	end
	function command.numbered()
		--: returns(OfGitShortlog)
		return made({ "--numbered" }, {})
	end
	function command.summary()
		--: returns(OfGitShortlog)
		return made({ "--summary" }, {})
	end
	function command.email()
		--: returns(OfGitShortlog)
		return made({ "--email" }, {})
	end
	function command.format(value)
		--: is(value, Optional(String))
		--: returns(OfGitShortlog)
		if value then return made({ "--format=" .. words.checked_text(value) }, {  }) end return made({ "--format" }, {})
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ "--date=" .. words.checked_text(value) }, {  })
	end
	function command.group(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ "--group=" .. words.checked_text(value) }, {  })
	end
	function command.committer()
		--: returns(OfGitShortlog)
		return made({ "--committer" }, {})
	end
	function command.w(value)
		--: is(value, Optional(String))
		--: returns(OfGitShortlog)
		if value then return made({ "-w" .. words.checked_text(value) }, {  }) end return made({ "-w" }, {})
	end
	function command.max_count(value)
		--: is(value, Number)
		--: returns(OfGitShortlog)
		return made({ "--max-count=" .. words.text_from_number(value) }, {  })
	end
	function command.max_count_oldest(value)
		--: is(value, Number)
		--: returns(OfGitShortlog)
		return made({ "--max-count-oldest=" .. words.text_from_number(value) }, {  })
	end
	function command.skip(value)
		--: is(value, Number)
		--: returns(OfGitShortlog)
		return made({ "--skip=" .. words.text_from_number(value) }, {  })
	end
	function command.since(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ "--since=" .. words.checked_text(value) }, {  })
	end
	function command.after(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ "--after=" .. words.checked_text(value) }, {  })
	end
	function command.since_as_filter(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ "--since-as-filter=" .. words.checked_text(value) }, {  })
	end
	function command.until_(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ "--until=" .. words.checked_text(value) }, {  })
	end
	function command.before(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ "--before=" .. words.checked_text(value) }, {  })
	end
	function command.author(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ "--author=" .. words.checked_text(value) }, {  })
	end
	function command.committer_(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ "--committer=" .. words.checked_text(value) }, {  })
	end
	function command.grep_reflog(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ "--grep-reflog=" .. words.checked_text(value) }, {  })
	end
	function command.grep(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ "--grep=" .. words.checked_text(value) }, {  })
	end
	function command.all_match()
		--: returns(OfGitShortlog)
		return made({ "--all-match" }, {})
	end
	function command.invert_grep()
		--: returns(OfGitShortlog)
		return made({ "--invert-grep" }, {})
	end
	function command.regexp_ignore_case()
		--: returns(OfGitShortlog)
		return made({ "--regexp-ignore-case" }, {})
	end
	function command.basic_regexp()
		--: returns(OfGitShortlog)
		return made({ "--basic-regexp" }, {})
	end
	function command.extended_regexp()
		--: returns(OfGitShortlog)
		return made({ "--extended-regexp" }, {})
	end
	function command.fixed_strings()
		--: returns(OfGitShortlog)
		return made({ "--fixed-strings" }, {})
	end
	function command.perl_regexp()
		--: returns(OfGitShortlog)
		return made({ "--perl-regexp" }, {})
	end
	function command.remove_empty()
		--: returns(OfGitShortlog)
		return made({ "--remove-empty" }, {})
	end
	function command.merges()
		--: returns(OfGitShortlog)
		return made({ "--merges" }, {})
	end
	function command.no_merges()
		--: returns(OfGitShortlog)
		return made({ "--no-merges" }, {})
	end
	function command.min_parents(value)
		--: is(value, Number)
		--: returns(OfGitShortlog)
		return made({ "--min-parents=" .. words.text_from_number(value) }, {  })
	end
	function command.max_parents(value)
		--: is(value, Number)
		--: returns(OfGitShortlog)
		return made({ "--max-parents=" .. words.text_from_number(value) }, {  })
	end
	function command.no_min_parents()
		--: returns(OfGitShortlog)
		return made({ "--no-min-parents" }, {})
	end
	function command.no_max_parents()
		--: returns(OfGitShortlog)
		return made({ "--no-max-parents" }, {})
	end
	function command.first_parent()
		--: returns(OfGitShortlog)
		return made({ "--first-parent" }, {})
	end
	function command.exclude_first_parent_only()
		--: returns(OfGitShortlog)
		return made({ "--exclude-first-parent-only" }, {})
	end
	function command.maximal_only()
		--: returns(OfGitShortlog)
		return made({ "--maximal-only" }, {})
	end
	function command.not_()
		--: returns(OfGitShortlog)
		return made({ "--not" }, {})
	end
	function command.all()
		--: returns(OfGitShortlog)
		return made({ "--all" }, {})
	end
	function command.branches(value)
		--: is(value, Optional(String))
		--: returns(OfGitShortlog)
		if value then return made({ "--branches=" .. words.checked_text(value) }, {  }) end return made({ "--branches" }, {})
	end
	function command.tags(value)
		--: is(value, Optional(String))
		--: returns(OfGitShortlog)
		if value then return made({ "--tags=" .. words.checked_text(value) }, {  }) end return made({ "--tags" }, {})
	end
	function command.remotes(value)
		--: is(value, Optional(String))
		--: returns(OfGitShortlog)
		if value then return made({ "--remotes=" .. words.checked_text(value) }, {  }) end return made({ "--remotes" }, {})
	end
	function command.glob(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ "--glob=" .. words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfGitShortlog)
		return made({ "--exclude=" .. words.checked_text(value) }, {  })
	end
	function command.exclude_hidden(value)
		--: is(value, OneOf("fetch", "receive", "uploadpack"))
		--: returns(OfGitShortlog)
		return made({ "--exclude-hidden=" .. value }, {  })
	end
	function command.reflog()
		--: returns(OfGitShortlog)
		return made({ "--reflog" }, {})
	end
	function command.alternate_refs()
		--: returns(OfGitShortlog)
		return made({ "--alternate-refs" }, {})
	end
	function command.single_worktree()
		--: returns(OfGitShortlog)
		return made({ "--single-worktree" }, {})
	end
	function command.ignore_missing()
		--: returns(OfGitShortlog)
		return made({ "--ignore-missing" }, {})
	end
	function command.bisect()
		--: returns(OfGitShortlog)
		return made({ "--bisect" }, {})
	end
	function command.stdin()
		--: returns(OfGitShortlog)
		return made({ "--stdin" }, {})
	end
	function command.cherry_mark()
		--: returns(OfGitShortlog)
		return made({ "--cherry-mark" }, {})
	end
	function command.cherry_pick()
		--: returns(OfGitShortlog)
		return made({ "--cherry-pick" }, {})
	end
	function command.left_only()
		--: returns(OfGitShortlog)
		return made({ "--left-only" }, {})
	end
	function command.right_only()
		--: returns(OfGitShortlog)
		return made({ "--right-only" }, {})
	end
	function command.cherry()
		--: returns(OfGitShortlog)
		return made({ "--cherry" }, {})
	end
	function command.walk_reflogs()
		--: returns(OfGitShortlog)
		return made({ "--walk-reflogs" }, {})
	end
	function command.merge()
		--: returns(OfGitShortlog)
		return made({ "--merge" }, {})
	end
	function command.boundary()
		--: returns(OfGitShortlog)
		return made({ "--boundary" }, {})
	end
	function command.simplify_by_decoration()
		--: returns(OfGitShortlog)
		return made({ "--simplify-by-decoration" }, {})
	end
	function command.show_pulls()
		--: returns(OfGitShortlog)
		return made({ "--show-pulls" }, {})
	end
	function command.full_history()
		--: returns(OfGitShortlog)
		return made({ "--full-history" }, {})
	end
	function command.dense()
		--: returns(OfGitShortlog)
		return made({ "--dense" }, {})
	end
	function command.sparse()
		--: returns(OfGitShortlog)
		return made({ "--sparse" }, {})
	end
	function command.simplify_merges()
		--: returns(OfGitShortlog)
		return made({ "--simplify-merges" }, {})
	end
	function command.ancestry_path(value)
		--: is(value, Optional(String))
		--: returns(OfGitShortlog)
		if value then return made({ "--ancestry-path=" .. words.checked_text(value) }, {  }) end return made({ "--ancestry-path" }, {})
	end
	M.shortlog = command
end

--: OfGitShow = { is = "git show", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitShow)
		return { is = "git show", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitShow))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "show" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitShow)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ words.checked_text(value) }, {})
	end
	function command.pretty(value)
		--: is(value, Optional(String))
		--: returns(OfGitShow)
		if value then return made({ "--pretty=" .. words.checked_text(value) }, {  }) end return made({ "--pretty" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command.abbrev_commit()
		--: returns(OfGitShow)
		return made({ "--abbrev-commit" }, {})
	end
	function command.no_abbrev_commit()
		--: returns(OfGitShow)
		return made({ "--no-abbrev-commit" }, {})
	end
	function command.oneline()
		--: returns(OfGitShow)
		return made({ "--oneline" }, {})
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--encoding=" .. words.checked_text(value) }, {  })
	end
	function command.expand_tabs(value)
		--: is(value, Number)
		--: returns(OfGitShow)
		return made({ "--expand-tabs=" .. words.text_from_number(value) }, {  })
	end
	function command.expand_tabs_()
		--: returns(OfGitShow)
		return made({ "--expand-tabs" }, {})
	end
	function command.no_expand_tabs()
		--: returns(OfGitShow)
		return made({ "--no-expand-tabs" }, {})
	end
	function command.notes(value)
		--: is(value, Optional(String))
		--: returns(OfGitShow)
		if value then return made({ "--notes=" .. words.checked_text(value) }, {  }) end return made({ "--notes" }, {})
	end
	function command.no_notes()
		--: returns(OfGitShow)
		return made({ "--no-notes" }, {})
	end
	function command.show_notes_by_default()
		--: returns(OfGitShow)
		return made({ "--show-notes-by-default" }, {})
	end
	function command.show_notes(value)
		--: is(value, Optional(String))
		--: returns(OfGitShow)
		if value then return made({ "--show-notes=" .. words.checked_text(value) }, {  }) end return made({ "--show-notes" }, {})
	end
	function command.standard_notes()
		--: returns(OfGitShow)
		return made({ "--standard-notes" }, {})
	end
	function command.no_standard_notes()
		--: returns(OfGitShow)
		return made({ "--no-standard-notes" }, {})
	end
	function command.show_signature()
		--: returns(OfGitShow)
		return made({ "--show-signature" }, {})
	end
	function command.patch()
		--: returns(OfGitShow)
		return made({ "--patch" }, {})
	end
	function command.no_patch()
		--: returns(OfGitShow)
		return made({ "--no-patch" }, {})
	end
	function command.m()
		--: returns(OfGitShow)
		return made({ "-m" }, {})
	end
	function command.c()
		--: returns(OfGitShow)
		return made({ "-c" }, {})
	end
	function command.cc()
		--: returns(OfGitShow)
		return made({ "--cc" }, {})
	end
	function command.dd()
		--: returns(OfGitShow)
		return made({ "--dd" }, {})
	end
	function command.remerge_diff()
		--: returns(OfGitShow)
		return made({ "--remerge-diff" }, {})
	end
	function command.no_diff_merges()
		--: returns(OfGitShow)
		return made({ "--no-diff-merges" }, {})
	end
	function command.diff_merges(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--diff-merges=" .. words.checked_text(value) }, {  })
	end
	function command.combined_all_paths()
		--: returns(OfGitShow)
		return made({ "--combined-all-paths" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfGitShow)
		return made({ "--unified=" .. words.text_from_number(value) }, {  })
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfGitShow)
		return made({ "--output=" .. value.path }, { value })
	end
	function command.output_indicator_new(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--output-indicator-new=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_old(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--output-indicator-old=" .. words.checked_text(value) }, {  })
	end
	function command.output_indicator_context(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--output-indicator-context=" .. words.checked_text(value) }, {  })
	end
	function command.raw_()
		--: returns(OfGitShow)
		return made({ "--raw" }, {})
	end
	function command.patch_with_raw()
		--: returns(OfGitShow)
		return made({ "--patch-with-raw" }, {})
	end
	function command.t()
		--: returns(OfGitShow)
		return made({ "-t" }, {})
	end
	function command.indent_heuristic()
		--: returns(OfGitShow)
		return made({ "--indent-heuristic" }, {})
	end
	function command.no_indent_heuristic()
		--: returns(OfGitShow)
		return made({ "--no-indent-heuristic" }, {})
	end
	function command.minimal()
		--: returns(OfGitShow)
		return made({ "--minimal" }, {})
	end
	function command.patience()
		--: returns(OfGitShow)
		return made({ "--patience" }, {})
	end
	function command.histogram()
		--: returns(OfGitShow)
		return made({ "--histogram" }, {})
	end
	function command.anchored(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--anchored=" .. words.checked_text(value) }, {  })
	end
	function command.diff_algorithm(value)
		--: is(value, OneOf("patience", "minimal", "histogram", "myers"))
		--: returns(OfGitShow)
		return made({ "--diff-algorithm=" .. value }, {  })
	end
	function command.stat(value)
		--: is(value, Optional(String))
		--: returns(OfGitShow)
		if value then return made({ "--stat=" .. words.checked_text(value) }, {  }) end return made({ "--stat" }, {})
	end
	function command.compact_summary()
		--: returns(OfGitShow)
		return made({ "--compact-summary" }, {})
	end
	function command.numstat()
		--: returns(OfGitShow)
		return made({ "--numstat" }, {})
	end
	function command.shortstat()
		--: returns(OfGitShow)
		return made({ "--shortstat" }, {})
	end
	function command.dirstat(value)
		--: is(value, Optional(String))
		--: returns(OfGitShow)
		if value then return made({ "--dirstat=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat" }, {})
	end
	function command.cumulative()
		--: returns(OfGitShow)
		return made({ "--cumulative" }, {})
	end
	function command.dirstat_by_file(value)
		--: is(value, Optional(String))
		--: returns(OfGitShow)
		if value then return made({ "--dirstat-by-file=" .. words.checked_text(value) }, {  }) end return made({ "--dirstat-by-file" }, {})
	end
	function command.summary()
		--: returns(OfGitShow)
		return made({ "--summary" }, {})
	end
	function command.patch_with_stat()
		--: returns(OfGitShow)
		return made({ "--patch-with-stat" }, {})
	end
	function command.z()
		--: returns(OfGitShow)
		return made({ "-z" }, {})
	end
	function command.name_only()
		--: returns(OfGitShow)
		return made({ "--name-only" }, {})
	end
	function command.name_status()
		--: returns(OfGitShow)
		return made({ "--name-status" }, {})
	end
	function command.submodule(value)
		--: is(value, Optional(String))
		--: returns(OfGitShow)
		if value then return made({ "--submodule=" .. words.checked_text(value) }, {  }) end return made({ "--submodule" }, {})
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfGitShow)
		if value then return made({ "--color=" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.no_color()
		--: returns(OfGitShow)
		return made({ "--no-color" }, {})
	end
	function command.color_moved(value)
		--: is(value, Optional(String))
		--: returns(OfGitShow)
		if value then return made({ "--color-moved=" .. words.checked_text(value) }, {  }) end return made({ "--color-moved" }, {})
	end
	function command.no_color_moved()
		--: returns(OfGitShow)
		return made({ "--no-color-moved" }, {})
	end
	function command.color_moved_ws(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--color-moved-ws=" .. words.checked_text(value) }, {  })
	end
	function command.no_color_moved_ws()
		--: returns(OfGitShow)
		return made({ "--no-color-moved-ws" }, {})
	end
	function command.word_diff(value)
		--: is(value, Optional(String))
		--: returns(OfGitShow)
		if value then return made({ "--word-diff=" .. words.checked_text(value) }, {  }) end return made({ "--word-diff" }, {})
	end
	function command.word_diff_regex(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--word-diff-regex=" .. words.checked_text(value) }, {  })
	end
	function command.color_words(value)
		--: is(value, Optional(String))
		--: returns(OfGitShow)
		if value then return made({ "--color-words=" .. words.checked_text(value) }, {  }) end return made({ "--color-words" }, {})
	end
	function command.no_renames()
		--: returns(OfGitShow)
		return made({ "--no-renames" }, {})
	end
	function command.rename_empty()
		--: returns(OfGitShow)
		return made({ "--rename-empty" }, {})
	end
	function command.no_rename_empty()
		--: returns(OfGitShow)
		return made({ "--no-rename-empty" }, {})
	end
	function command.check()
		--: returns(OfGitShow)
		return made({ "--check" }, {})
	end
	function command.ws_error_highlight(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--ws-error-highlight=" .. words.checked_text(value) }, {  })
	end
	function command.full_index()
		--: returns(OfGitShow)
		return made({ "--full-index" }, {})
	end
	function command.binary()
		--: returns(OfGitShow)
		return made({ "--binary" }, {})
	end
	function command.abbrev(value)
		--: is(value, Optional(Number))
		--: returns(OfGitShow)
		if value then return made({ "--abbrev=" .. words.text_from_number(value) }, {  }) end return made({ "--abbrev" }, {})
	end
	function command.break_rewrites(value)
		--: is(value, Optional(String))
		--: returns(OfGitShow)
		if value then return made({ "--break-rewrites=" .. words.checked_text(value) }, {  }) end return made({ "--break-rewrites" }, {})
	end
	function command.find_renames(value)
		--: is(value, Optional(Number))
		--: returns(OfGitShow)
		if value then return made({ "--find-renames=" .. words.text_from_number(value) }, {  }) end return made({ "--find-renames" }, {})
	end
	function command.find_copies(value)
		--: is(value, Optional(Number))
		--: returns(OfGitShow)
		if value then return made({ "--find-copies=" .. words.text_from_number(value) }, {  }) end return made({ "--find-copies" }, {})
	end
	function command.find_copies_harder()
		--: returns(OfGitShow)
		return made({ "--find-copies-harder" }, {})
	end
	function command.irreversible_delete()
		--: returns(OfGitShow)
		return made({ "--irreversible-delete" }, {})
	end
	function command.l(value)
		--: is(value, Number)
		--: returns(OfGitShow)
		return made({ "-l" .. words.text_from_number(value) }, {  })
	end
	function command.diff_filter(value)
		--: is(value, Optional(String))
		--: returns(OfGitShow)
		if value then return made({ "--diff-filter=" .. words.checked_text(value) }, {  }) end return made({ "--diff-filter" }, {})
	end
	function command.S(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "-S" .. words.checked_text(value) }, {  })
	end
	function command.G(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "-G" .. words.checked_text(value) }, {  })
	end
	function command.find_object(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--find-object=" .. words.checked_text(value) }, {  })
	end
	function command.pickaxe_all()
		--: returns(OfGitShow)
		return made({ "--pickaxe-all" }, {})
	end
	function command.pickaxe_regex()
		--: returns(OfGitShow)
		return made({ "--pickaxe-regex" }, {})
	end
	function command.O(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "-O" .. words.checked_text(value) }, {  })
	end
	function command.skip_to(value)
		--: is(value, Place)
		--: returns(OfGitShow)
		return made({ "--skip-to=" .. value.path }, { value })
	end
	function command.rotate_to(value)
		--: is(value, Place)
		--: returns(OfGitShow)
		return made({ "--rotate-to=" .. value.path }, { value })
	end
	function command.R()
		--: returns(OfGitShow)
		return made({ "-R" }, {})
	end
	function command.relative(value)
		--: is(value, Optional(Place))
		--: returns(OfGitShow)
		if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {})
	end
	function command.no_relative()
		--: returns(OfGitShow)
		return made({ "--no-relative" }, {})
	end
	function command.text_()
		--: returns(OfGitShow)
		return made({ "--text" }, {})
	end
	function command.ignore_cr_at_eol()
		--: returns(OfGitShow)
		return made({ "--ignore-cr-at-eol" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfGitShow)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfGitShow)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfGitShow)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfGitShow)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_matching_lines(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--ignore-matching-lines=" .. words.checked_text(value) }, {  })
	end
	function command.inter_hunk_context(value)
		--: is(value, Number)
		--: returns(OfGitShow)
		return made({ "--inter-hunk-context=" .. words.text_from_number(value) }, {  })
	end
	function command.function_context()
		--: returns(OfGitShow)
		return made({ "--function-context" }, {})
	end
	function command.ext_diff()
		--: returns(OfGitShow)
		return made({ "--ext-diff" }, {})
	end
	function command.no_ext_diff()
		--: returns(OfGitShow)
		return made({ "--no-ext-diff" }, {})
	end
	function command.textconv()
		--: returns(OfGitShow)
		return made({ "--textconv" }, {})
	end
	function command.no_textconv()
		--: returns(OfGitShow)
		return made({ "--no-textconv" }, {})
	end
	function command.ignore_submodules(value)
		--: is(value, Optional(OneOf("none", "untracked", "dirty", "all")))
		--: returns(OfGitShow)
		if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {})
	end
	function command.src_prefix(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--src-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.dst_prefix(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--dst-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.no_prefix()
		--: returns(OfGitShow)
		return made({ "--no-prefix" }, {})
	end
	function command.default_prefix()
		--: returns(OfGitShow)
		return made({ "--default-prefix" }, {})
	end
	function command.line_prefix(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--line-prefix=" .. words.checked_text(value) }, {  })
	end
	function command.ita_invisible_in_index()
		--: returns(OfGitShow)
		return made({ "--ita-invisible-in-index" }, {})
	end
	function command.max_depth(value)
		--: is(value, String)
		--: returns(OfGitShow)
		return made({ "--max-depth=" .. words.checked_text(value) }, {  })
	end
	M.show = command
end

--: OfGitShowBranch = { is = "git show-branch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitShowBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitShowBranch)
		return { is = "git show-branch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitShowBranch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "show-branch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitShowBranch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitShowBranch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitShowBranch)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfGitShowBranch)
		return made({ "--all" }, {})
	end
	function command.remotes()
		--: returns(OfGitShowBranch)
		return made({ "--remotes" }, {})
	end
	function command.reflog()
		--: returns(OfGitShowBranch)
		return made({ "--reflog" }, {})
	end
	function command.remotes_()
		--: returns(OfGitShowBranch)
		return made({ "--remotes" }, {})
	end
	function command.all_()
		--: returns(OfGitShowBranch)
		return made({ "--all" }, {})
	end
	function command.current()
		--: returns(OfGitShowBranch)
		return made({ "--current" }, {})
	end
	function command.topo_order()
		--: returns(OfGitShowBranch)
		return made({ "--topo-order" }, {})
	end
	function command.date_order()
		--: returns(OfGitShowBranch)
		return made({ "--date-order" }, {})
	end
	function command.sparse()
		--: returns(OfGitShowBranch)
		return made({ "--sparse" }, {})
	end
	function command.more(value)
		--: is(value, Number)
		--: returns(OfGitShowBranch)
		return made({ "--more=" .. words.text_from_number(value) }, {  })
	end
	function command.list()
		--: returns(OfGitShowBranch)
		return made({ "--list" }, {})
	end
	function command.merge_base()
		--: returns(OfGitShowBranch)
		return made({ "--merge-base" }, {})
	end
	function command.independent()
		--: returns(OfGitShowBranch)
		return made({ "--independent" }, {})
	end
	function command.no_name()
		--: returns(OfGitShowBranch)
		return made({ "--no-name" }, {})
	end
	function command.sha1_name()
		--: returns(OfGitShowBranch)
		return made({ "--sha1-name" }, {})
	end
	function command.topics()
		--: returns(OfGitShowBranch)
		return made({ "--topics" }, {})
	end
	function command.reflog_(value)
		--: is(value, Optional(String))
		--: returns(OfGitShowBranch)
		if value then return made({ "--reflog=" .. words.checked_text(value) }, {  }) end return made({ "--reflog" }, {})
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfGitShowBranch)
		if value then return made({ "--color=" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.no_color()
		--: returns(OfGitShowBranch)
		return made({ "--no-color" }, {})
	end
	M.show_branch = command
end

--: OfGitShowIndex = { is = "git show-index", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitShowIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitShowIndex)
		return { is = "git show-index", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitShowIndex))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "show-index" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitShowIndex)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitShowIndex)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitShowIndex)
		return made({ words.checked_text(value) }, {})
	end
	function command.object_format(value)
		--: is(value, String)
		--: returns(OfGitShowIndex)
		return made({ "--object-format=" .. words.checked_text(value) }, {  })
	end
	M.show_index = command
end

--: OfGitShowRef = { is = "git show-ref", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitShowRef, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitShowRef)
		return { is = "git show-ref", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitShowRef))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "show-ref" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitShowRef)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitShowRef)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitShowRef)
		return made({ words.checked_text(value) }, {})
	end
	function command.dereference()
		--: returns(OfGitShowRef)
		return made({ "--dereference" }, {})
	end
	function command.quiet()
		--: returns(OfGitShowRef)
		return made({ "--quiet" }, {})
	end
	function command.head()
		--: returns(OfGitShowRef)
		return made({ "--head" }, {})
	end
	function command.branches()
		--: returns(OfGitShowRef)
		return made({ "--branches" }, {})
	end
	function command.tags()
		--: returns(OfGitShowRef)
		return made({ "--tags" }, {})
	end
	function command.dereference_()
		--: returns(OfGitShowRef)
		return made({ "--dereference" }, {})
	end
	function command.hash(value)
		--: is(value, Optional(Number))
		--: returns(OfGitShowRef)
		if value then return made({ "--hash=" .. words.text_from_number(value) }, {  }) end return made({ "--hash" }, {})
	end
	function command.verify()
		--: returns(OfGitShowRef)
		return made({ "--verify" }, {})
	end
	function command.exists()
		--: returns(OfGitShowRef)
		return made({ "--exists" }, {})
	end
	function command.abbrev(value)
		--: is(value, Optional(Number))
		--: returns(OfGitShowRef)
		if value then return made({ "--abbrev=" .. words.text_from_number(value) }, {  }) end return made({ "--abbrev" }, {})
	end
	function command.quiet_()
		--: returns(OfGitShowRef)
		return made({ "--quiet" }, {})
	end
	function command.exclude_existing(value)
		--: is(value, Optional(String))
		--: returns(OfGitShowRef)
		if value then return made({ "--exclude-existing=" .. words.checked_text(value) }, {  }) end return made({ "--exclude-existing" }, {})
	end
	M.show_ref = command
end

--: OfGitSparseCheckout = { is = "git sparse-checkout", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSparseCheckout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSparseCheckout)
		return { is = "git sparse-checkout", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSparseCheckout))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "sparse-checkout" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckout)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSparseCheckout)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckout)
		return made({ words.checked_text(value) }, {})
	end
	M.sparse_checkout = command
end

--: OfGitSparseCheckoutAdd = { is = "git sparse-checkout add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSparseCheckoutAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSparseCheckoutAdd)
		return { is = "git sparse-checkout add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSparseCheckoutAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "sparse-checkout", "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSparseCheckoutAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutAdd)
		return made({ words.checked_text(value) }, {})
	end
	M.sparse_checkout_add = command
end

--: OfGitSparseCheckoutCheckRules = { is = "git sparse-checkout check-rules", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSparseCheckoutCheckRules, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSparseCheckoutCheckRules)
		return { is = "git sparse-checkout check-rules", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSparseCheckoutCheckRules))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "sparse-checkout", "check-rules" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutCheckRules)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSparseCheckoutCheckRules)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutCheckRules)
		return made({ words.checked_text(value) }, {})
	end
	M.sparse_checkout_check_rules = command
end

--: OfGitSparseCheckoutClean = { is = "git sparse-checkout clean", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSparseCheckoutClean, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSparseCheckoutClean)
		return { is = "git sparse-checkout clean", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSparseCheckoutClean))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "sparse-checkout", "clean" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutClean)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSparseCheckoutClean)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutClean)
		return made({ words.checked_text(value) }, {})
	end
	M.sparse_checkout_clean = command
end

--: OfGitSparseCheckoutDisable = { is = "git sparse-checkout disable", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSparseCheckoutDisable, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSparseCheckoutDisable)
		return { is = "git sparse-checkout disable", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSparseCheckoutDisable))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "sparse-checkout", "disable" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutDisable)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSparseCheckoutDisable)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutDisable)
		return made({ words.checked_text(value) }, {})
	end
	M.sparse_checkout_disable = command
end

--: OfGitSparseCheckoutInit = { is = "git sparse-checkout init", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSparseCheckoutInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSparseCheckoutInit)
		return { is = "git sparse-checkout init", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSparseCheckoutInit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "sparse-checkout", "init" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutInit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSparseCheckoutInit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutInit)
		return made({ words.checked_text(value) }, {})
	end
	M.sparse_checkout_init = command
end

--: OfGitSparseCheckoutList = { is = "git sparse-checkout list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSparseCheckoutList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSparseCheckoutList)
		return { is = "git sparse-checkout list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSparseCheckoutList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "sparse-checkout", "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSparseCheckoutList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutList)
		return made({ words.checked_text(value) }, {})
	end
	M.sparse_checkout_list = command
end

--: OfGitSparseCheckoutReapply = { is = "git sparse-checkout reapply", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSparseCheckoutReapply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSparseCheckoutReapply)
		return { is = "git sparse-checkout reapply", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSparseCheckoutReapply))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "sparse-checkout", "reapply" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutReapply)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSparseCheckoutReapply)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutReapply)
		return made({ words.checked_text(value) }, {})
	end
	M.sparse_checkout_reapply = command
end

--: OfGitSparseCheckoutSet = { is = "git sparse-checkout set", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSparseCheckoutSet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSparseCheckoutSet)
		return { is = "git sparse-checkout set", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSparseCheckoutSet))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "sparse-checkout", "set" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutSet)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSparseCheckoutSet)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSparseCheckoutSet)
		return made({ words.checked_text(value) }, {})
	end
	M.sparse_checkout_set = command
end

--: OfGitStage = { is = "git stage", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitStage, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitStage)
		return { is = "git stage", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitStage))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "stage" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitStage)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitStage)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitStage)
		return made({ words.checked_text(value) }, {})
	end
	M.stage = command
end

--: OfGitStash = { is = "git stash", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitStash, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitStash)
		return { is = "git stash", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitStash))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "stash" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitStash)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitStash)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitStash)
		return made({ words.checked_text(value) }, {})
	end
	function command.include_untracked()
		--: returns(OfGitStash)
		return made({ "--include-untracked" }, {})
	end
	function command.quiet()
		--: returns(OfGitStash)
		return made({ "--quiet" }, {})
	end
	function command.label_theirs(value)
		--: is(value, String)
		--: returns(OfGitStash)
		return made({ "--label-theirs=" .. words.checked_text(value) }, {  })
	end
	function command.label_base(value)
		--: is(value, String)
		--: returns(OfGitStash)
		return made({ "--label-base=" .. words.checked_text(value) }, {  })
	end
	function command.patch()
		--: returns(OfGitStash)
		return made({ "--patch" }, {})
	end
	function command.staged()
		--: returns(OfGitStash)
		return made({ "--staged" }, {})
	end
	function command.m()
		--: returns(OfGitStash)
		return made({ "-m" }, {})
	end
	function command.message()
		--: returns(OfGitStash)
		return made({ "--message" }, {})
	end
	function command.all()
		--: returns(OfGitStash)
		return made({ "--all" }, {})
	end
	function command.include_untracked_()
		--: returns(OfGitStash)
		return made({ "--include-untracked" }, {})
	end
	function command.no_include_untracked()
		--: returns(OfGitStash)
		return made({ "--no-include-untracked" }, {})
	end
	function command.only_untracked()
		--: returns(OfGitStash)
		return made({ "--only-untracked" }, {})
	end
	function command.index()
		--: returns(OfGitStash)
		return made({ "--index" }, {})
	end
	function command.label_ours(value)
		--: is(value, String)
		--: returns(OfGitStash)
		return made({ "--label-ours=" .. words.checked_text(value) }, {  })
	end
	function command.label_theirs_(value)
		--: is(value, String)
		--: returns(OfGitStash)
		return made({ "--label-theirs=" .. words.checked_text(value) }, {  })
	end
	function command.label_base_(value)
		--: is(value, String)
		--: returns(OfGitStash)
		return made({ "--label-base=" .. words.checked_text(value) }, {  })
	end
	function command.keep_index()
		--: returns(OfGitStash)
		return made({ "--keep-index" }, {})
	end
	function command.no_keep_index()
		--: returns(OfGitStash)
		return made({ "--no-keep-index" }, {})
	end
	function command.patch_()
		--: returns(OfGitStash)
		return made({ "--patch" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfGitStash)
		return made({ "--unified=" .. words.text_from_number(value) }, {  })
	end
	function command.inter_hunk_context(value)
		--: is(value, Number)
		--: returns(OfGitStash)
		return made({ "--inter-hunk-context=" .. words.text_from_number(value) }, {  })
	end
	function command.staged_()
		--: returns(OfGitStash)
		return made({ "--staged" }, {})
	end
	function command.pathspec_from_file(value)
		--: is(value, Place)
		--: returns(OfGitStash)
		return made({ "--pathspec-from-file=" .. value.path }, { value })
	end
	function command.pathspec_file_nul()
		--: returns(OfGitStash)
		return made({ "--pathspec-file-nul" }, {})
	end
	function command.quiet_()
		--: returns(OfGitStash)
		return made({ "--quiet" }, {})
	end
	function command.print()
		--: returns(OfGitStash)
		return made({ "--print" }, {})
	end
	function command.to_ref(value)
		--: is(value, String)
		--: returns(OfGitStash)
		return made({ "--to-ref", words.checked_text(value) }, {  })
	end
	M.stash = command
end

--: OfGitStashApply = { is = "git stash apply", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitStashApply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitStashApply)
		return { is = "git stash apply", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitStashApply))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "stash", "apply" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitStashApply)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitStashApply)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitStashApply)
		return made({ words.checked_text(value) }, {})
	end
	function command.index()
		--: returns(OfGitStashApply)
		return made({ "--index" }, {})
	end
	function command.q()
		--: returns(OfGitStashApply)
		return made({ "-q" }, {})
	end
	function command.quiet()
		--: returns(OfGitStashApply)
		return made({ "--quiet" }, {})
	end
	M.stash_apply = command
end

--: OfGitStashBranch = { is = "git stash branch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitStashBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitStashBranch)
		return { is = "git stash branch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitStashBranch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "stash", "branch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitStashBranch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitStashBranch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitStashBranch)
		return made({ words.checked_text(value) }, {})
	end
	M.stash_branch = command
end

--: OfGitStashDrop = { is = "git stash drop", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitStashDrop, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitStashDrop)
		return { is = "git stash drop", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitStashDrop))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "stash", "drop" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitStashDrop)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitStashDrop)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitStashDrop)
		return made({ words.checked_text(value) }, {})
	end
	function command.q()
		--: returns(OfGitStashDrop)
		return made({ "-q" }, {})
	end
	function command.quiet()
		--: returns(OfGitStashDrop)
		return made({ "--quiet" }, {})
	end
	M.stash_drop = command
end

--: OfGitStashExport = { is = "git stash export", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitStashExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitStashExport)
		return { is = "git stash export", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitStashExport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "stash", "export" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitStashExport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitStashExport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitStashExport)
		return made({ words.checked_text(value) }, {})
	end
	function command.print()
		--: returns(OfGitStashExport)
		return made({ "--print" }, {})
	end
	function command.to_ref(value)
		--: is(value, String)
		--: returns(OfGitStashExport)
		return made({ "--to-ref", words.checked_text(value) }, {  })
	end
	M.stash_export = command
end

--: OfGitStashImport = { is = "git stash import", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitStashImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitStashImport)
		return { is = "git stash import", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitStashImport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "stash", "import" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitStashImport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitStashImport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitStashImport)
		return made({ words.checked_text(value) }, {})
	end
	M.stash_import = command
end

--: OfGitStashList = { is = "git stash list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitStashList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitStashList)
		return { is = "git stash list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitStashList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "stash", "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitStashList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitStashList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitStashList)
		return made({ words.checked_text(value) }, {})
	end
	M.stash_list = command
end

--: OfGitStashPop = { is = "git stash pop", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitStashPop, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitStashPop)
		return { is = "git stash pop", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitStashPop))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "stash", "pop" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitStashPop)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitStashPop)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitStashPop)
		return made({ words.checked_text(value) }, {})
	end
	function command.index()
		--: returns(OfGitStashPop)
		return made({ "--index" }, {})
	end
	function command.q()
		--: returns(OfGitStashPop)
		return made({ "-q" }, {})
	end
	function command.quiet()
		--: returns(OfGitStashPop)
		return made({ "--quiet" }, {})
	end
	M.stash_pop = command
end

--: OfGitStashPush = { is = "git stash push", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitStashPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitStashPush)
		return { is = "git stash push", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitStashPush))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "stash", "push" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitStashPush)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitStashPush)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitStashPush)
		return made({ words.checked_text(value) }, {})
	end
	function command.p()
		--: returns(OfGitStashPush)
		return made({ "-p" }, {})
	end
	function command.patch()
		--: returns(OfGitStashPush)
		return made({ "--patch" }, {})
	end
	function command.S()
		--: returns(OfGitStashPush)
		return made({ "-S" }, {})
	end
	function command.staged()
		--: returns(OfGitStashPush)
		return made({ "--staged" }, {})
	end
	function command.k()
		--: returns(OfGitStashPush)
		return made({ "-k" }, {})
	end
	function command.u()
		--: returns(OfGitStashPush)
		return made({ "-u" }, {})
	end
	function command.include_untracked()
		--: returns(OfGitStashPush)
		return made({ "--include-untracked" }, {})
	end
	function command.a()
		--: returns(OfGitStashPush)
		return made({ "-a" }, {})
	end
	function command.all()
		--: returns(OfGitStashPush)
		return made({ "--all" }, {})
	end
	function command.q()
		--: returns(OfGitStashPush)
		return made({ "-q" }, {})
	end
	function command.quiet()
		--: returns(OfGitStashPush)
		return made({ "--quiet" }, {})
	end
	function command.m()
		--: returns(OfGitStashPush)
		return made({ "-m" }, {})
	end
	function command.message()
		--: returns(OfGitStashPush)
		return made({ "--message" }, {})
	end
	function command.pathspec_from_file(value)
		--: is(value, Place)
		--: returns(OfGitStashPush)
		return made({ "--pathspec-from-file=" .. value.path }, { value })
	end
	function command.pathspec_file_nul()
		--: returns(OfGitStashPush)
		return made({ "--pathspec-file-nul" }, {})
	end
	M.stash_push = command
end

--: OfGitStashSave = { is = "git stash save", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitStashSave, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitStashSave)
		return { is = "git stash save", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitStashSave))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "stash", "save" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitStashSave)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitStashSave)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitStashSave)
		return made({ words.checked_text(value) }, {})
	end
	function command.p()
		--: returns(OfGitStashSave)
		return made({ "-p" }, {})
	end
	function command.patch()
		--: returns(OfGitStashSave)
		return made({ "--patch" }, {})
	end
	function command.S()
		--: returns(OfGitStashSave)
		return made({ "-S" }, {})
	end
	function command.staged()
		--: returns(OfGitStashSave)
		return made({ "--staged" }, {})
	end
	function command.k()
		--: returns(OfGitStashSave)
		return made({ "-k" }, {})
	end
	function command.u()
		--: returns(OfGitStashSave)
		return made({ "-u" }, {})
	end
	function command.include_untracked()
		--: returns(OfGitStashSave)
		return made({ "--include-untracked" }, {})
	end
	function command.a()
		--: returns(OfGitStashSave)
		return made({ "-a" }, {})
	end
	function command.all()
		--: returns(OfGitStashSave)
		return made({ "--all" }, {})
	end
	function command.q()
		--: returns(OfGitStashSave)
		return made({ "-q" }, {})
	end
	function command.quiet()
		--: returns(OfGitStashSave)
		return made({ "--quiet" }, {})
	end
	M.stash_save = command
end

--: OfGitStashShow = { is = "git stash show", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitStashShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitStashShow)
		return { is = "git stash show", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitStashShow))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "stash", "show" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitStashShow)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitStashShow)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitStashShow)
		return made({ words.checked_text(value) }, {})
	end
	function command.u()
		--: returns(OfGitStashShow)
		return made({ "-u" }, {})
	end
	function command.include_untracked()
		--: returns(OfGitStashShow)
		return made({ "--include-untracked" }, {})
	end
	function command.only_untracked()
		--: returns(OfGitStashShow)
		return made({ "--only-untracked" }, {})
	end
	M.stash_show = command
end

--: OfGitStatus = { is = "git status", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitStatus)
		return { is = "git status", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitStatus))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "status" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitStatus)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitStatus)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitStatus)
		return made({ words.checked_text(value) }, {})
	end
	function command.short()
		--: returns(OfGitStatus)
		return made({ "--short" }, {})
	end
	function command.branch()
		--: returns(OfGitStatus)
		return made({ "--branch" }, {})
	end
	function command.show_stash()
		--: returns(OfGitStatus)
		return made({ "--show-stash" }, {})
	end
	function command.porcelain(value)
		--: is(value, Optional(String))
		--: returns(OfGitStatus)
		if value then return made({ "--porcelain=" .. words.checked_text(value) }, {  }) end return made({ "--porcelain" }, {})
	end
	function command.long()
		--: returns(OfGitStatus)
		return made({ "--long" }, {})
	end
	function command.verbose()
		--: returns(OfGitStatus)
		return made({ "--verbose" }, {})
	end
	function command.untracked_files(value)
		--: is(value, Optional(String))
		--: returns(OfGitStatus)
		if value then return made({ "--untracked-files=" .. words.checked_text(value) }, {  }) end return made({ "--untracked-files" }, {})
	end
	function command.ignore_submodules(value)
		--: is(value, Optional(String))
		--: returns(OfGitStatus)
		if value then return made({ "--ignore-submodules=" .. words.checked_text(value) }, {  }) end return made({ "--ignore-submodules" }, {})
	end
	function command.ignored(value)
		--: is(value, Optional(String))
		--: returns(OfGitStatus)
		if value then return made({ "--ignored=" .. words.checked_text(value) }, {  }) end return made({ "--ignored" }, {})
	end
	function command.z()
		--: returns(OfGitStatus)
		return made({ "-z" }, {})
	end
	function command.column(value)
		--: is(value, Optional(String))
		--: returns(OfGitStatus)
		if value then return made({ "--column=" .. words.checked_text(value) }, {  }) end return made({ "--column" }, {})
	end
	function command.no_column()
		--: returns(OfGitStatus)
		return made({ "--no-column" }, {})
	end
	function command.ahead_behind()
		--: returns(OfGitStatus)
		return made({ "--ahead-behind" }, {})
	end
	function command.no_ahead_behind()
		--: returns(OfGitStatus)
		return made({ "--no-ahead-behind" }, {})
	end
	function command.renames()
		--: returns(OfGitStatus)
		return made({ "--renames" }, {})
	end
	function command.no_renames()
		--: returns(OfGitStatus)
		return made({ "--no-renames" }, {})
	end
	function command.find_renames(value)
		--: is(value, Optional(Number))
		--: returns(OfGitStatus)
		if value then return made({ "--find-renames=" .. words.text_from_number(value) }, {  }) end return made({ "--find-renames" }, {})
	end
	M.status = command
end

--: OfGitStripspace = { is = "git stripspace", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitStripspace, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitStripspace)
		return { is = "git stripspace", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitStripspace))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "stripspace" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitStripspace)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitStripspace)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitStripspace)
		return made({ words.checked_text(value) }, {})
	end
	function command.strip_comments()
		--: returns(OfGitStripspace)
		return made({ "--strip-comments" }, {})
	end
	function command.comment_lines()
		--: returns(OfGitStripspace)
		return made({ "--comment-lines" }, {})
	end
	function command.strip_comments_()
		--: returns(OfGitStripspace)
		return made({ "--strip-comments" }, {})
	end
	function command.comment_lines_()
		--: returns(OfGitStripspace)
		return made({ "--comment-lines" }, {})
	end
	M.stripspace = command
end

--: OfGitSubmodule = { is = "git submodule", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubmodule, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubmodule)
		return { is = "git submodule", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubmodule))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "submodule" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubmodule)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubmodule)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubmodule)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfGitSubmodule)
		return made({ "--quiet" }, {})
	end
	function command.force()
		--: returns(OfGitSubmodule)
		return made({ "--force" }, {})
	end
	function command.quiet_()
		--: returns(OfGitSubmodule)
		return made({ "--quiet" }, {})
	end
	function command.progress()
		--: returns(OfGitSubmodule)
		return made({ "--progress" }, {})
	end
	function command.all()
		--: returns(OfGitSubmodule)
		return made({ "--all" }, {})
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfGitSubmodule)
		return made({ "--branch=" .. words.checked_text(value) }, {  })
	end
	function command.force_()
		--: returns(OfGitSubmodule)
		return made({ "--force" }, {})
	end
	function command.cached()
		--: returns(OfGitSubmodule)
		return made({ "--cached" }, {})
	end
	function command.files()
		--: returns(OfGitSubmodule)
		return made({ "--files" }, {})
	end
	function command.summary_limit(value)
		--: is(value, Number)
		--: returns(OfGitSubmodule)
		return made({ "--summary-limit=" .. words.text_from_number(value) }, {  })
	end
	function command.remote()
		--: returns(OfGitSubmodule)
		return made({ "--remote" }, {})
	end
	function command.no_fetch()
		--: returns(OfGitSubmodule)
		return made({ "--no-fetch" }, {})
	end
	function command.checkout()
		--: returns(OfGitSubmodule)
		return made({ "--checkout" }, {})
	end
	function command.merge()
		--: returns(OfGitSubmodule)
		return made({ "--merge" }, {})
	end
	function command.rebase()
		--: returns(OfGitSubmodule)
		return made({ "--rebase" }, {})
	end
	function command.init()
		--: returns(OfGitSubmodule)
		return made({ "--init" }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfGitSubmodule)
		return made({ "--name=" .. words.checked_text(value) }, {  })
	end
	function command.reference(value)
		--: is(value, String)
		--: returns(OfGitSubmodule)
		return made({ "--reference=" .. words.checked_text(value) }, {  })
	end
	function command.dissociate()
		--: returns(OfGitSubmodule)
		return made({ "--dissociate" }, {})
	end
	function command.recursive()
		--: returns(OfGitSubmodule)
		return made({ "--recursive" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGitSubmodule)
		return made({ "--depth=" .. words.checked_text(value) }, {  })
	end
	function command.recommend_shallow()
		--: returns(OfGitSubmodule)
		return made({ "--recommend-shallow" }, {})
	end
	function command.no_recommend_shallow()
		--: returns(OfGitSubmodule)
		return made({ "--no-recommend-shallow" }, {})
	end
	function command.jobs(value)
		--: is(value, Number)
		--: returns(OfGitSubmodule)
		return made({ "--jobs=" .. words.text_from_number(value) }, {  })
	end
	function command.single_branch()
		--: returns(OfGitSubmodule)
		return made({ "--single-branch" }, {})
	end
	function command.no_single_branch()
		--: returns(OfGitSubmodule)
		return made({ "--no-single-branch" }, {})
	end
	M.submodule = command
end

--: OfGitSubmoduleAdd = { is = "git submodule add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubmoduleAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubmoduleAdd)
		return { is = "git submodule add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubmoduleAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "submodule", "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubmoduleAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.b(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleAdd)
		return made({ "-b", words.checked_text(value) }, {  })
	end
	function command.f()
		--: returns(OfGitSubmoduleAdd)
		return made({ "-f" }, {})
	end
	function command.force()
		--: returns(OfGitSubmoduleAdd)
		return made({ "--force" }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleAdd)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.reference(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleAdd)
		return made({ "--reference", words.checked_text(value) }, {  })
	end
	function command.ref_format(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleAdd)
		return made({ "--ref-format", words.checked_text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleAdd)
		return made({ "--depth", words.checked_text(value) }, {  })
	end
	M.submodule_add = command
end

--: OfGitSubmoduleDeinit = { is = "git submodule deinit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubmoduleDeinit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubmoduleDeinit)
		return { is = "git submodule deinit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubmoduleDeinit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "submodule", "deinit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleDeinit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubmoduleDeinit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleDeinit)
		return made({ words.checked_text(value) }, {})
	end
	function command.f()
		--: returns(OfGitSubmoduleDeinit)
		return made({ "-f" }, {})
	end
	function command.force()
		--: returns(OfGitSubmoduleDeinit)
		return made({ "--force" }, {})
	end
	function command.all()
		--: returns(OfGitSubmoduleDeinit)
		return made({ "--all" }, {})
	end
	M.submodule_deinit = command
end

--: OfGitSubmoduleForeach = { is = "git submodule foreach", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubmoduleForeach, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubmoduleForeach)
		return { is = "git submodule foreach", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubmoduleForeach))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "submodule", "foreach" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleForeach)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubmoduleForeach)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleForeach)
		return made({ words.checked_text(value) }, {})
	end
	function command.recursive()
		--: returns(OfGitSubmoduleForeach)
		return made({ "--recursive" }, {})
	end
	M.submodule_foreach = command
end

--: OfGitSubmoduleInit = { is = "git submodule init", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubmoduleInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubmoduleInit)
		return { is = "git submodule init", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubmoduleInit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "submodule", "init" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleInit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubmoduleInit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleInit)
		return made({ words.checked_text(value) }, {})
	end
	M.submodule_init = command
end

--: OfGitSubmoduleSetBranch = { is = "git submodule set-branch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubmoduleSetBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubmoduleSetBranch)
		return { is = "git submodule set-branch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubmoduleSetBranch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "submodule", "set-branch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleSetBranch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubmoduleSetBranch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleSetBranch)
		return made({ words.checked_text(value) }, {})
	end
	function command.b()
		--: returns(OfGitSubmoduleSetBranch)
		return made({ "-b" }, {})
	end
	function command.branch()
		--: returns(OfGitSubmoduleSetBranch)
		return made({ "--branch" }, {})
	end
	function command.d()
		--: returns(OfGitSubmoduleSetBranch)
		return made({ "-d" }, {})
	end
	function command.default()
		--: returns(OfGitSubmoduleSetBranch)
		return made({ "--default" }, {})
	end
	M.submodule_set_branch = command
end

--: OfGitSubmoduleSetUrl = { is = "git submodule set-url", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubmoduleSetUrl, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubmoduleSetUrl)
		return { is = "git submodule set-url", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubmoduleSetUrl))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "submodule", "set-url" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleSetUrl)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubmoduleSetUrl)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleSetUrl)
		return made({ words.checked_text(value) }, {})
	end
	M.submodule_set_url = command
end

--: OfGitSubmoduleStatus = { is = "git submodule status", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubmoduleStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubmoduleStatus)
		return { is = "git submodule status", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubmoduleStatus))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "submodule", "status" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleStatus)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubmoduleStatus)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleStatus)
		return made({ words.checked_text(value) }, {})
	end
	function command.cached()
		--: returns(OfGitSubmoduleStatus)
		return made({ "--cached" }, {})
	end
	function command.recursive()
		--: returns(OfGitSubmoduleStatus)
		return made({ "--recursive" }, {})
	end
	M.submodule_status = command
end

--: OfGitSubmoduleSummary = { is = "git submodule summary", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubmoduleSummary, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubmoduleSummary)
		return { is = "git submodule summary", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubmoduleSummary))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "submodule", "summary" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleSummary)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubmoduleSummary)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleSummary)
		return made({ words.checked_text(value) }, {})
	end
	function command.cached()
		--: returns(OfGitSubmoduleSummary)
		return made({ "--cached" }, {})
	end
	function command.files()
		--: returns(OfGitSubmoduleSummary)
		return made({ "--files" }, {})
	end
	function command.n()
		--: returns(OfGitSubmoduleSummary)
		return made({ "-n" }, {})
	end
	function command.summary_limit()
		--: returns(OfGitSubmoduleSummary)
		return made({ "--summary-limit" }, {})
	end
	M.submodule_summary = command
end

--: OfGitSubmoduleSync = { is = "git submodule sync", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubmoduleSync, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubmoduleSync)
		return { is = "git submodule sync", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubmoduleSync))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "submodule", "sync" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleSync)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubmoduleSync)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleSync)
		return made({ words.checked_text(value) }, {})
	end
	function command.recursive()
		--: returns(OfGitSubmoduleSync)
		return made({ "--recursive" }, {})
	end
	M.submodule_sync = command
end

--: OfGitSubmoduleUpdate = { is = "git submodule update", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubmoduleUpdate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubmoduleUpdate)
		return { is = "git submodule update", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubmoduleUpdate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "submodule", "update" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleUpdate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubmoduleUpdate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleUpdate)
		return made({ words.checked_text(value) }, {})
	end
	function command.init()
		--: returns(OfGitSubmoduleUpdate)
		return made({ "--init" }, {})
	end
	function command.remote()
		--: returns(OfGitSubmoduleUpdate)
		return made({ "--remote" }, {})
	end
	function command.N()
		--: returns(OfGitSubmoduleUpdate)
		return made({ "-N" }, {})
	end
	function command.no_fetch()
		--: returns(OfGitSubmoduleUpdate)
		return made({ "--no-fetch" }, {})
	end
	function command.f()
		--: returns(OfGitSubmoduleUpdate)
		return made({ "-f" }, {})
	end
	function command.force()
		--: returns(OfGitSubmoduleUpdate)
		return made({ "--force" }, {})
	end
	function command.checkout()
		--: returns(OfGitSubmoduleUpdate)
		return made({ "--checkout" }, {})
	end
	function command.rebase()
		--: returns(OfGitSubmoduleUpdate)
		return made({ "--rebase" }, {})
	end
	function command.merge()
		--: returns(OfGitSubmoduleUpdate)
		return made({ "--merge" }, {})
	end
	function command.reference(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleUpdate)
		return made({ "--reference=" .. words.checked_text(value) }, {  })
	end
	function command.ref_format(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleUpdate)
		return made({ "--ref-format=" .. words.checked_text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleUpdate)
		return made({ "--depth=" .. words.checked_text(value) }, {  })
	end
	function command.recursive()
		--: returns(OfGitSubmoduleUpdate)
		return made({ "--recursive" }, {})
	end
	function command.jobs(value)
		--: is(value, Number)
		--: returns(OfGitSubmoduleUpdate)
		return made({ "--jobs", words.text_from_number(value) }, {  })
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfGitSubmoduleUpdate)
		return made({ "--filter=" .. words.checked_text(value) }, {  })
	end
	M.submodule_update = command
end

--: OfGitSubtree = { is = "git subtree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubtree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubtree)
		return { is = "git subtree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubtree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "subtree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubtree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubtree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubtree)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfGitSubtree)
		return made({ "--quiet" }, {})
	end
	function command.debug()
		--: returns(OfGitSubtree)
		return made({ "--debug" }, {})
	end
	function command.prefix(value)
		--: is(value, String)
		--: returns(OfGitSubtree)
		return made({ "--prefix=" .. words.checked_text(value) }, {  })
	end
	function command.gpg_sign(value)
		--: is(value, Optional(String))
		--: returns(OfGitSubtree)
		if value then return made({ "--gpg-sign=" .. words.checked_text(value) }, {  }) end return made({ "--gpg-sign" }, {})
	end
	function command.no_gpg_sign()
		--: returns(OfGitSubtree)
		return made({ "--no-gpg-sign" }, {})
	end
	function command.squash()
		--: returns(OfGitSubtree)
		return made({ "--squash" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfGitSubtree)
		return made({ "--message=" .. words.checked_text(value) }, {  })
	end
	function command.annotate(value)
		--: is(value, String)
		--: returns(OfGitSubtree)
		return made({ "--annotate=" .. words.checked_text(value) }, {  })
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfGitSubtree)
		return made({ "--branch=" .. words.checked_text(value) }, {  })
	end
	function command.ignore_joins()
		--: returns(OfGitSubtree)
		return made({ "--ignore-joins" }, {})
	end
	function command.onto(value)
		--: is(value, String)
		--: returns(OfGitSubtree)
		return made({ "--onto=" .. words.checked_text(value) }, {  })
	end
	function command.rejoin()
		--: returns(OfGitSubtree)
		return made({ "--rejoin" }, {})
	end
	M.subtree = command
end

--: OfGitSubtreeAdd = { is = "git subtree add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubtreeAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubtreeAdd)
		return { is = "git subtree add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubtreeAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "subtree", "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubtreeAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubtreeAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubtreeAdd)
		return made({ words.checked_text(value) }, {})
	end
	M.subtree_add = command
end

--: OfGitSubtreeMerge = { is = "git subtree merge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubtreeMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubtreeMerge)
		return { is = "git subtree merge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubtreeMerge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "subtree", "merge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubtreeMerge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubtreeMerge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubtreeMerge)
		return made({ words.checked_text(value) }, {})
	end
	M.subtree_merge = command
end

--: OfGitSubtreePull = { is = "git subtree pull", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubtreePull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubtreePull)
		return { is = "git subtree pull", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubtreePull))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "subtree", "pull" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubtreePull)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubtreePull)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubtreePull)
		return made({ words.checked_text(value) }, {})
	end
	M.subtree_pull = command
end

--: OfGitSubtreePush = { is = "git subtree push", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubtreePush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubtreePush)
		return { is = "git subtree push", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubtreePush))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "subtree", "push" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubtreePush)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubtreePush)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubtreePush)
		return made({ words.checked_text(value) }, {})
	end
	M.subtree_push = command
end

--: OfGitSubtreeSplit = { is = "git subtree split", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSubtreeSplit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSubtreeSplit)
		return { is = "git subtree split", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSubtreeSplit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "subtree", "split" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSubtreeSplit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSubtreeSplit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSubtreeSplit)
		return made({ words.checked_text(value) }, {})
	end
	M.subtree_split = command
end

--: OfGitSvn = { is = "git svn", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvn, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvn)
		return { is = "git svn", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvn))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvn)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvn)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvn)
		return made({ words.checked_text(value) }, {})
	end
	function command.shared(value)
		--: is(value, Optional(OneOf("false", "true", "umask", "group", "all", "world", "everybody")))
		--: returns(OfGitSvn)
		if value then return made({ "--shared=" .. value }, {  }) end return made({ "--shared" }, {})
	end
	function command.template(value)
		--: is(value, Place)
		--: returns(OfGitSvn)
		return made({ "--template=" .. value.path }, { value })
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfGitSvn)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.rmdir()
		--: returns(OfGitSvn)
		return made({ "--rmdir" }, {})
	end
	function command.edit()
		--: returns(OfGitSvn)
		return made({ "--edit" }, {})
	end
	function command.find_copies_harder()
		--: returns(OfGitSvn)
		return made({ "--find-copies-harder" }, {})
	end
	function command.authors_file(value)
		--: is(value, Place)
		--: returns(OfGitSvn)
		return made({ "--authors-file=" .. value.path }, { value })
	end
	function command.authors_prog(value)
		--: is(value, Place)
		--: returns(OfGitSvn)
		return made({ "--authors-prog=" .. value.path }, { value })
	end
	function command.quiet()
		--: returns(OfGitSvn)
		return made({ "--quiet" }, {})
	end
	function command.merge()
		--: returns(OfGitSvn)
		return made({ "--merge" }, {})
	end
	function command.strategy(value)
		--: is(value, String)
		--: returns(OfGitSvn)
		return made({ "--strategy=" .. words.checked_text(value) }, {  })
	end
	function command.rebase_merges()
		--: returns(OfGitSvn)
		return made({ "--rebase-merges" }, {})
	end
	function command.dry_run()
		--: returns(OfGitSvn)
		return made({ "--dry-run" }, {})
	end
	function command.use_log_author()
		--: returns(OfGitSvn)
		return made({ "--use-log-author" }, {})
	end
	function command.add_author_from()
		--: returns(OfGitSvn)
		return made({ "--add-author-from" }, {})
	end
	function command.id(value)
		--: is(value, String)
		--: returns(OfGitSvn)
		return made({ "--id", words.checked_text(value) }, {  })
	end
	function command.svn_remote(value)
		--: is(value, String)
		--: returns(OfGitSvn)
		return made({ "--svn-remote", words.checked_text(value) }, {  })
	end
	function command.follow_parent()
		--: returns(OfGitSvn)
		return made({ "--follow-parent" }, {})
	end
	M.svn = command
end

--: OfGitSvnBlame = { is = "git svn blame", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnBlame, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnBlame)
		return { is = "git svn blame", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnBlame))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "blame" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnBlame)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnBlame)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnBlame)
		return made({ words.checked_text(value) }, {})
	end
	function command.git_format()
		--: returns(OfGitSvnBlame)
		return made({ "--git-format" }, {})
	end
	M.svn_blame = command
end

--: OfGitSvnBranch = { is = "git svn branch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnBranch)
		return { is = "git svn branch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnBranch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "branch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnBranch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnBranch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnBranch)
		return made({ words.checked_text(value) }, {})
	end
	function command.message()
		--: returns(OfGitSvnBranch)
		return made({ "--message" }, {})
	end
	function command.tag()
		--: returns(OfGitSvnBranch)
		return made({ "--tag" }, {})
	end
	function command.destination(value)
		--: is(value, Place)
		--: returns(OfGitSvnBranch)
		return made({ "--destination=" .. value.path }, { value })
	end
	function command.username()
		--: returns(OfGitSvnBranch)
		return made({ "--username" }, {})
	end
	function command.commit_url()
		--: returns(OfGitSvnBranch)
		return made({ "--commit-url" }, {})
	end
	function command.parents()
		--: returns(OfGitSvnBranch)
		return made({ "--parents" }, {})
	end
	M.svn_branch = command
end

--: OfGitSvnClone = { is = "git svn clone", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnClone)
		return { is = "git svn clone", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnClone))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "clone" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnClone)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnClone)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnClone)
		return made({ words.checked_text(value) }, {})
	end
	function command.preserve_empty_dirs()
		--: returns(OfGitSvnClone)
		return made({ "--preserve-empty-dirs" }, {})
	end
	function command.placeholder_filename(value)
		--: is(value, Place)
		--: returns(OfGitSvnClone)
		return made({ "--placeholder-filename=" .. value.path }, { value })
	end
	M.svn_clone = command
end

--: OfGitSvnCommitDiff = { is = "git svn commit-diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnCommitDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnCommitDiff)
		return { is = "git svn commit-diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnCommitDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "commit-diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnCommitDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnCommitDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnCommitDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfGitSvnCommitDiff)
		return made({ "--message=" .. words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfGitSvnCommitDiff)
		return made({ "--file=" .. value.path }, { value })
	end
	M.svn_commit_diff = command
end

--: OfGitSvnCreateIgnore = { is = "git svn create-ignore", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnCreateIgnore, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnCreateIgnore)
		return { is = "git svn create-ignore", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnCreateIgnore))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "create-ignore" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnCreateIgnore)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnCreateIgnore)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnCreateIgnore)
		return made({ words.checked_text(value) }, {})
	end
	M.svn_create_ignore = command
end

--: OfGitSvnDcommit = { is = "git svn dcommit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnDcommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnDcommit)
		return { is = "git svn dcommit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnDcommit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "dcommit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnDcommit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnDcommit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnDcommit)
		return made({ words.checked_text(value) }, {})
	end
	function command.no_rebase()
		--: returns(OfGitSvnDcommit)
		return made({ "--no-rebase" }, {})
	end
	function command.commit_url(value)
		--: is(value, String)
		--: returns(OfGitSvnDcommit)
		return made({ "--commit-url", words.checked_text(value) }, {  })
	end
	function command.mergeinfo(value)
		--: is(value, String)
		--: returns(OfGitSvnDcommit)
		return made({ "--mergeinfo=" .. words.checked_text(value) }, {  })
	end
	function command.interactive()
		--: returns(OfGitSvnDcommit)
		return made({ "--interactive" }, {})
	end
	M.svn_dcommit = command
end

--: OfGitSvnFetch = { is = "git svn fetch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnFetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnFetch)
		return { is = "git svn fetch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnFetch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "fetch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnFetch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnFetch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnFetch)
		return made({ words.checked_text(value) }, {})
	end
	function command.localtime()
		--: returns(OfGitSvnFetch)
		return made({ "--localtime" }, {})
	end
	function command.parent()
		--: returns(OfGitSvnFetch)
		return made({ "--parent" }, {})
	end
	function command.ignore_refs(value)
		--: is(value, String)
		--: returns(OfGitSvnFetch)
		return made({ "--ignore-refs=" .. words.checked_text(value) }, {  })
	end
	function command.ignore_paths(value)
		--: is(value, String)
		--: returns(OfGitSvnFetch)
		return made({ "--ignore-paths=" .. words.checked_text(value) }, {  })
	end
	function command.include_paths(value)
		--: is(value, String)
		--: returns(OfGitSvnFetch)
		return made({ "--include-paths=" .. words.checked_text(value) }, {  })
	end
	function command.log_window_size(value)
		--: is(value, Number)
		--: returns(OfGitSvnFetch)
		return made({ "--log-window-size=" .. words.text_from_number(value) }, {  })
	end
	M.svn_fetch = command
end

--: OfGitSvnFindRev = { is = "git svn find-rev", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnFindRev, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnFindRev)
		return { is = "git svn find-rev", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnFindRev))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "find-rev" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnFindRev)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnFindRev)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnFindRev)
		return made({ words.checked_text(value) }, {})
	end
	function command.before()
		--: returns(OfGitSvnFindRev)
		return made({ "--before" }, {})
	end
	function command.after()
		--: returns(OfGitSvnFindRev)
		return made({ "--after" }, {})
	end
	M.svn_find_rev = command
end

--: OfGitSvnGc = { is = "git svn gc", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnGc, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnGc)
		return { is = "git svn gc", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnGc))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "gc" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnGc)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnGc)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnGc)
		return made({ words.checked_text(value) }, {})
	end
	M.svn_gc = command
end

--: OfGitSvnInfo = { is = "git svn info", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnInfo)
		return { is = "git svn info", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnInfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "info" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnInfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnInfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnInfo)
		return made({ words.checked_text(value) }, {})
	end
	M.svn_info = command
end

--: OfGitSvnInit = { is = "git svn init", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnInit)
		return { is = "git svn init", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnInit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "init" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnInit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnInit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnInit)
		return made({ words.checked_text(value) }, {})
	end
	function command.trunk(value)
		--: is(value, String)
		--: returns(OfGitSvnInit)
		return made({ "--trunk=" .. words.checked_text(value) }, {  })
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfGitSvnInit)
		return made({ "--tags=" .. words.checked_text(value) }, {  })
	end
	function command.branches(value)
		--: is(value, String)
		--: returns(OfGitSvnInit)
		return made({ "--branches=" .. words.checked_text(value) }, {  })
	end
	function command.stdlayout()
		--: returns(OfGitSvnInit)
		return made({ "--stdlayout" }, {})
	end
	function command.no_metadata()
		--: returns(OfGitSvnInit)
		return made({ "--no-metadata" }, {})
	end
	function command.use_svm_props()
		--: returns(OfGitSvnInit)
		return made({ "--use-svm-props" }, {})
	end
	function command.use_svnsync_props()
		--: returns(OfGitSvnInit)
		return made({ "--use-svnsync-props" }, {})
	end
	function command.rewrite_root(value)
		--: is(value, String)
		--: returns(OfGitSvnInit)
		return made({ "--rewrite-root=" .. words.checked_text(value) }, {  })
	end
	function command.rewrite_uuid(value)
		--: is(value, String)
		--: returns(OfGitSvnInit)
		return made({ "--rewrite-uuid=" .. words.checked_text(value) }, {  })
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfGitSvnInit)
		return made({ "--username=" .. words.checked_text(value) }, {  })
	end
	function command.prefix(value)
		--: is(value, String)
		--: returns(OfGitSvnInit)
		return made({ "--prefix=" .. words.checked_text(value) }, {  })
	end
	function command.ignore_refs(value)
		--: is(value, String)
		--: returns(OfGitSvnInit)
		return made({ "--ignore-refs=" .. words.checked_text(value) }, {  })
	end
	function command.ignore_paths(value)
		--: is(value, String)
		--: returns(OfGitSvnInit)
		return made({ "--ignore-paths=" .. words.checked_text(value) }, {  })
	end
	function command.include_paths(value)
		--: is(value, String)
		--: returns(OfGitSvnInit)
		return made({ "--include-paths=" .. words.checked_text(value) }, {  })
	end
	function command.no_minimize_url()
		--: returns(OfGitSvnInit)
		return made({ "--no-minimize-url" }, {})
	end
	M.svn_init = command
end

--: OfGitSvnLog = { is = "git svn log", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnLog)
		return { is = "git svn log", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnLog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "log" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnLog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnLog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnLog)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfGitSvnLog)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfGitSvnLog)
		return made({ "--verbose" }, {})
	end
	function command.limit(value)
		--: is(value, Number)
		--: returns(OfGitSvnLog)
		return made({ "--limit=" .. words.text_from_number(value) }, {  })
	end
	function command.incremental()
		--: returns(OfGitSvnLog)
		return made({ "--incremental" }, {})
	end
	function command.show_commit()
		--: returns(OfGitSvnLog)
		return made({ "--show-commit" }, {})
	end
	function command.oneline()
		--: returns(OfGitSvnLog)
		return made({ "--oneline" }, {})
	end
	M.svn_log = command
end

--: OfGitSvnMkdirs = { is = "git svn mkdirs", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnMkdirs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnMkdirs)
		return { is = "git svn mkdirs", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnMkdirs))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "mkdirs" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnMkdirs)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnMkdirs)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnMkdirs)
		return made({ words.checked_text(value) }, {})
	end
	M.svn_mkdirs = command
end

--: OfGitSvnPropget = { is = "git svn propget", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnPropget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnPropget)
		return { is = "git svn propget", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnPropget))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "propget" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnPropget)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnPropget)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnPropget)
		return made({ words.checked_text(value) }, {})
	end
	M.svn_propget = command
end

--: OfGitSvnProplist = { is = "git svn proplist", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnProplist, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnProplist)
		return { is = "git svn proplist", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnProplist))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "proplist" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnProplist)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnProplist)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnProplist)
		return made({ words.checked_text(value) }, {})
	end
	M.svn_proplist = command
end

--: OfGitSvnPropset = { is = "git svn propset", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnPropset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnPropset)
		return { is = "git svn propset", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnPropset))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "propset" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnPropset)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnPropset)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnPropset)
		return made({ words.checked_text(value) }, {})
	end
	M.svn_propset = command
end

--: OfGitSvnRebase = { is = "git svn rebase", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnRebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnRebase)
		return { is = "git svn rebase", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnRebase))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "rebase" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnRebase)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnRebase)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnRebase)
		return made({ words.checked_text(value) }, {})
	end
	function command.local_()
		--: returns(OfGitSvnRebase)
		return made({ "--local" }, {})
	end
	M.svn_rebase = command
end

--: OfGitSvnReset = { is = "git svn reset", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnReset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnReset)
		return { is = "git svn reset", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnReset))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "reset" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnReset)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnReset)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnReset)
		return made({ words.checked_text(value) }, {})
	end
	function command.revision(value)
		--: is(value, Number)
		--: returns(OfGitSvnReset)
		return made({ "--revision=" .. words.text_from_number(value) }, {  })
	end
	function command.parent()
		--: returns(OfGitSvnReset)
		return made({ "--parent" }, {})
	end
	M.svn_reset = command
end

--: OfGitSvnSetTree = { is = "git svn set-tree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnSetTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnSetTree)
		return { is = "git svn set-tree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnSetTree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "set-tree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnSetTree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnSetTree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnSetTree)
		return made({ words.checked_text(value) }, {})
	end
	M.svn_set_tree = command
end

--: OfGitSvnShowExternals = { is = "git svn show-externals", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnShowExternals, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnShowExternals)
		return { is = "git svn show-externals", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnShowExternals))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "show-externals" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnShowExternals)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnShowExternals)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnShowExternals)
		return made({ words.checked_text(value) }, {})
	end
	M.svn_show_externals = command
end

--: OfGitSvnShowIgnore = { is = "git svn show-ignore", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnShowIgnore, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnShowIgnore)
		return { is = "git svn show-ignore", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnShowIgnore))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "show-ignore" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnShowIgnore)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnShowIgnore)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnShowIgnore)
		return made({ words.checked_text(value) }, {})
	end
	M.svn_show_ignore = command
end

--: OfGitSvnSvn = { is = "git svn svn", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnSvn, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnSvn)
		return { is = "git svn svn", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnSvn))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "svn" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnSvn)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnSvn)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnSvn)
		return made({ words.checked_text(value) }, {})
	end
	M.svn_svn = command
end

--: OfGitSvnTag = { is = "git svn tag", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSvnTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSvnTag)
		return { is = "git svn tag", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSvnTag))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "svn", "tag" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSvnTag)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSvnTag)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSvnTag)
		return made({ words.checked_text(value) }, {})
	end
	M.svn_tag = command
end

--: OfGitSwitch = { is = "git switch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSwitch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSwitch)
		return { is = "git switch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSwitch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "switch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSwitch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSwitch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSwitch)
		return made({ words.checked_text(value) }, {})
	end
	function command.no_guess()
		--: returns(OfGitSwitch)
		return made({ "--no-guess" }, {})
	end
	function command.detach()
		--: returns(OfGitSwitch)
		return made({ "--detach" }, {})
	end
	function command.create(value)
		--: is(value, String)
		--: returns(OfGitSwitch)
		return made({ "--create", words.checked_text(value) }, {  })
	end
	function command.force_create(value)
		--: is(value, String)
		--: returns(OfGitSwitch)
		return made({ "--force-create", words.checked_text(value) }, {  })
	end
	function command.detach_()
		--: returns(OfGitSwitch)
		return made({ "--detach" }, {})
	end
	function command.guess()
		--: returns(OfGitSwitch)
		return made({ "--guess" }, {})
	end
	function command.no_guess_()
		--: returns(OfGitSwitch)
		return made({ "--no-guess" }, {})
	end
	function command.force()
		--: returns(OfGitSwitch)
		return made({ "--force" }, {})
	end
	function command.discard_changes()
		--: returns(OfGitSwitch)
		return made({ "--discard-changes" }, {})
	end
	function command.merge()
		--: returns(OfGitSwitch)
		return made({ "--merge" }, {})
	end
	function command.conflict(value)
		--: is(value, String)
		--: returns(OfGitSwitch)
		return made({ "--conflict=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfGitSwitch)
		return made({ "--quiet" }, {})
	end
	function command.progress()
		--: returns(OfGitSwitch)
		return made({ "--progress" }, {})
	end
	function command.no_progress()
		--: returns(OfGitSwitch)
		return made({ "--no-progress" }, {})
	end
	function command.track(value)
		--: is(value, Optional(OneOf("direct", "inherit")))
		--: returns(OfGitSwitch)
		if value then return made({ "--track", value }, {  }) end return made({ "--track" }, {})
	end
	function command.no_track()
		--: returns(OfGitSwitch)
		return made({ "--no-track" }, {})
	end
	function command.orphan(value)
		--: is(value, String)
		--: returns(OfGitSwitch)
		return made({ "--orphan", words.checked_text(value) }, {  })
	end
	function command.ignore_other_worktrees()
		--: returns(OfGitSwitch)
		return made({ "--ignore-other-worktrees" }, {})
	end
	function command.recurse_submodules()
		--: returns(OfGitSwitch)
		return made({ "--recurse-submodules" }, {})
	end
	function command.no_recurse_submodules()
		--: returns(OfGitSwitch)
		return made({ "--no-recurse-submodules" }, {})
	end
	M.switch = command
end

--: OfGitSymbolicRef = { is = "git symbolic-ref", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitSymbolicRef, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitSymbolicRef)
		return { is = "git symbolic-ref", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitSymbolicRef))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "symbolic-ref" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitSymbolicRef)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitSymbolicRef)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitSymbolicRef)
		return made({ words.checked_text(value) }, {})
	end
	function command.no_recurse()
		--: returns(OfGitSymbolicRef)
		return made({ "--no-recurse" }, {})
	end
	function command.delete()
		--: returns(OfGitSymbolicRef)
		return made({ "--delete" }, {})
	end
	function command.delete_()
		--: returns(OfGitSymbolicRef)
		return made({ "--delete" }, {})
	end
	function command.quiet()
		--: returns(OfGitSymbolicRef)
		return made({ "--quiet" }, {})
	end
	function command.short()
		--: returns(OfGitSymbolicRef)
		return made({ "--short" }, {})
	end
	function command.recurse()
		--: returns(OfGitSymbolicRef)
		return made({ "--recurse" }, {})
	end
	function command.no_recurse_()
		--: returns(OfGitSymbolicRef)
		return made({ "--no-recurse" }, {})
	end
	function command.m(value)
		--: is(value, String)
		--: returns(OfGitSymbolicRef)
		return made({ "-m", words.checked_text(value) }, {  })
	end
	M.symbolic_ref = command
end

--: OfGitTag = { is = "git tag", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitTag)
		return { is = "git tag", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitTag))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "tag" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitTag)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitTag)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitTag)
		return made({ words.checked_text(value) }, {})
	end
	function command.annotate()
		--: returns(OfGitTag)
		return made({ "--annotate" }, {})
	end
	function command.sign()
		--: returns(OfGitTag)
		return made({ "--sign" }, {})
	end
	function command.no_sign()
		--: returns(OfGitTag)
		return made({ "--no-sign" }, {})
	end
	function command.local_user(value)
		--: is(value, String)
		--: returns(OfGitTag)
		return made({ "--local-user=" .. words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfGitTag)
		return made({ "--force" }, {})
	end
	function command.delete()
		--: returns(OfGitTag)
		return made({ "--delete" }, {})
	end
	function command.verify()
		--: returns(OfGitTag)
		return made({ "--verify" }, {})
	end
	function command.n(value)
		--: is(value, Number)
		--: returns(OfGitTag)
		return made({ "-n" .. words.text_from_number(value) }, {  })
	end
	function command.list()
		--: returns(OfGitTag)
		return made({ "--list" }, {})
	end
	function command.sort(value)
		--: is(value, String)
		--: returns(OfGitTag)
		return made({ "--sort=" .. words.checked_text(value) }, {  })
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfGitTag)
		if value then return made({ "--color=" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.ignore_case()
		--: returns(OfGitTag)
		return made({ "--ignore-case" }, {})
	end
	function command.omit_empty()
		--: returns(OfGitTag)
		return made({ "--omit-empty" }, {})
	end
	function command.column(value)
		--: is(value, Optional(String))
		--: returns(OfGitTag)
		if value then return made({ "--column=" .. words.checked_text(value) }, {  }) end return made({ "--column" }, {})
	end
	function command.no_column()
		--: returns(OfGitTag)
		return made({ "--no-column" }, {})
	end
	function command.contains(value)
		--: is(value, Optional(String))
		--: returns(OfGitTag)
		if value then return made({ "--contains", words.checked_text(value) }, {  }) end return made({ "--contains" }, {})
	end
	function command.no_contains(value)
		--: is(value, Optional(String))
		--: returns(OfGitTag)
		if value then return made({ "--no-contains", words.checked_text(value) }, {  }) end return made({ "--no-contains" }, {})
	end
	function command.merged(value)
		--: is(value, Optional(String))
		--: returns(OfGitTag)
		if value then return made({ "--merged", words.checked_text(value) }, {  }) end return made({ "--merged" }, {})
	end
	function command.no_merged(value)
		--: is(value, Optional(String))
		--: returns(OfGitTag)
		if value then return made({ "--no-merged", words.checked_text(value) }, {  }) end return made({ "--no-merged" }, {})
	end
	function command.points_at(value)
		--: is(value, Optional(String))
		--: returns(OfGitTag)
		if value then return made({ "--points-at", words.checked_text(value) }, {  }) end return made({ "--points-at" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfGitTag)
		return made({ "--message=" .. words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfGitTag)
		return made({ "--file=" .. value.path }, { value })
	end
	function command.trailer(value)
		--: is(value, String)
		--: returns(OfGitTag)
		return made({ "--trailer", words.checked_text(value) }, {  })
	end
	function command.edit()
		--: returns(OfGitTag)
		return made({ "--edit" }, {})
	end
	function command.cleanup(value)
		--: is(value, String)
		--: returns(OfGitTag)
		return made({ "--cleanup=" .. words.checked_text(value) }, {  })
	end
	function command.create_reflog()
		--: returns(OfGitTag)
		return made({ "--create-reflog" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfGitTag)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	M.tag = command
end

--: OfGitUnpackFile = { is = "git unpack-file", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitUnpackFile, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitUnpackFile)
		return { is = "git unpack-file", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitUnpackFile))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "unpack-file" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitUnpackFile)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitUnpackFile)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitUnpackFile)
		return made({ words.checked_text(value) }, {})
	end
	M.unpack_file = command
end

--: OfGitUnpackObjects = { is = "git unpack-objects", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitUnpackObjects, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitUnpackObjects)
		return { is = "git unpack-objects", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitUnpackObjects))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "unpack-objects" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitUnpackObjects)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitUnpackObjects)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitUnpackObjects)
		return made({ words.checked_text(value) }, {})
	end
	function command.n()
		--: returns(OfGitUnpackObjects)
		return made({ "-n" }, {})
	end
	function command.q()
		--: returns(OfGitUnpackObjects)
		return made({ "-q" }, {})
	end
	function command.r()
		--: returns(OfGitUnpackObjects)
		return made({ "-r" }, {})
	end
	function command.strict()
		--: returns(OfGitUnpackObjects)
		return made({ "--strict" }, {})
	end
	function command.max_input_size(value)
		--: is(value, String)
		--: returns(OfGitUnpackObjects)
		return made({ "--max-input-size=" .. words.checked_text(value) }, {  })
	end
	M.unpack_objects = command
end

--: OfGitUpdateIndex = { is = "git update-index", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitUpdateIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitUpdateIndex)
		return { is = "git update-index", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitUpdateIndex))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "update-index" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitUpdateIndex)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitUpdateIndex)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitUpdateIndex)
		return made({ words.checked_text(value) }, {})
	end
	function command.add()
		--: returns(OfGitUpdateIndex)
		return made({ "--add" }, {})
	end
	function command.remove()
		--: returns(OfGitUpdateIndex)
		return made({ "--remove" }, {})
	end
	function command.refresh()
		--: returns(OfGitUpdateIndex)
		return made({ "--refresh" }, {})
	end
	function command.q()
		--: returns(OfGitUpdateIndex)
		return made({ "-q" }, {})
	end
	function command.ignore_submodules()
		--: returns(OfGitUpdateIndex)
		return made({ "--ignore-submodules" }, {})
	end
	function command.unmerged()
		--: returns(OfGitUpdateIndex)
		return made({ "--unmerged" }, {})
	end
	function command.ignore_missing()
		--: returns(OfGitUpdateIndex)
		return made({ "--ignore-missing" }, {})
	end
	function command.cacheinfo(value)
		--: is(value, String)
		--: returns(OfGitUpdateIndex)
		return made({ "--cacheinfo", words.checked_text(value) }, {  })
	end
	function command.cacheinfo_(value, value_2, value_3)
		--: is(value, String); is(value_2, String); is(value_3, Place)
		--: returns(OfGitUpdateIndex)
		return made({ "--cacheinfo", words.checked_text(value), words.checked_text(value_2), value_3.path }, { value_3 })
	end
	function command.index_info()
		--: returns(OfGitUpdateIndex)
		return made({ "--index-info" }, {})
	end
	function command.chmod(value)
		--: is(value, String)
		--: returns(OfGitUpdateIndex)
		return made({ "--chmod=" .. words.checked_text(value) }, {  })
	end
	function command.assume_unchanged()
		--: returns(OfGitUpdateIndex)
		return made({ "--assume-unchanged" }, {})
	end
	function command.no_assume_unchanged()
		--: returns(OfGitUpdateIndex)
		return made({ "--no-assume-unchanged" }, {})
	end
	function command.really_refresh()
		--: returns(OfGitUpdateIndex)
		return made({ "--really-refresh" }, {})
	end
	function command.skip_worktree()
		--: returns(OfGitUpdateIndex)
		return made({ "--skip-worktree" }, {})
	end
	function command.no_skip_worktree()
		--: returns(OfGitUpdateIndex)
		return made({ "--no-skip-worktree" }, {})
	end
	function command.ignore_skip_worktree_entries()
		--: returns(OfGitUpdateIndex)
		return made({ "--ignore-skip-worktree-entries" }, {})
	end
	function command.no_ignore_skip_worktree_entries()
		--: returns(OfGitUpdateIndex)
		return made({ "--no-ignore-skip-worktree-entries" }, {})
	end
	function command.fsmonitor_valid()
		--: returns(OfGitUpdateIndex)
		return made({ "--fsmonitor-valid" }, {})
	end
	function command.no_fsmonitor_valid()
		--: returns(OfGitUpdateIndex)
		return made({ "--no-fsmonitor-valid" }, {})
	end
	function command.again()
		--: returns(OfGitUpdateIndex)
		return made({ "--again" }, {})
	end
	function command.unresolve()
		--: returns(OfGitUpdateIndex)
		return made({ "--unresolve" }, {})
	end
	function command.info_only()
		--: returns(OfGitUpdateIndex)
		return made({ "--info-only" }, {})
	end
	function command.force_remove()
		--: returns(OfGitUpdateIndex)
		return made({ "--force-remove" }, {})
	end
	function command.replace()
		--: returns(OfGitUpdateIndex)
		return made({ "--replace" }, {})
	end
	function command.stdin()
		--: returns(OfGitUpdateIndex)
		return made({ "--stdin" }, {})
	end
	function command.verbose()
		--: returns(OfGitUpdateIndex)
		return made({ "--verbose" }, {})
	end
	function command.index_version(value)
		--: is(value, Number)
		--: returns(OfGitUpdateIndex)
		return made({ "--index-version", words.text_from_number(value) }, {  })
	end
	function command.show_index_version()
		--: returns(OfGitUpdateIndex)
		return made({ "--show-index-version" }, {})
	end
	function command.z()
		--: returns(OfGitUpdateIndex)
		return made({ "-z" }, {})
	end
	function command.split_index()
		--: returns(OfGitUpdateIndex)
		return made({ "--split-index" }, {})
	end
	function command.no_split_index()
		--: returns(OfGitUpdateIndex)
		return made({ "--no-split-index" }, {})
	end
	function command.untracked_cache()
		--: returns(OfGitUpdateIndex)
		return made({ "--untracked-cache" }, {})
	end
	function command.no_untracked_cache()
		--: returns(OfGitUpdateIndex)
		return made({ "--no-untracked-cache" }, {})
	end
	function command.test_untracked_cache()
		--: returns(OfGitUpdateIndex)
		return made({ "--test-untracked-cache" }, {})
	end
	function command.force_untracked_cache()
		--: returns(OfGitUpdateIndex)
		return made({ "--force-untracked-cache" }, {})
	end
	function command.fsmonitor()
		--: returns(OfGitUpdateIndex)
		return made({ "--fsmonitor" }, {})
	end
	function command.no_fsmonitor()
		--: returns(OfGitUpdateIndex)
		return made({ "--no-fsmonitor" }, {})
	end
	M.update_index = command
end

--: OfGitUpdateRef = { is = "git update-ref", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitUpdateRef, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitUpdateRef)
		return { is = "git update-ref", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitUpdateRef))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "update-ref" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitUpdateRef)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitUpdateRef)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitUpdateRef)
		return made({ words.checked_text(value) }, {})
	end
	function command.m(value)
		--: is(value, String)
		--: returns(OfGitUpdateRef)
		return made({ "-m", words.checked_text(value) }, {  })
	end
	function command.no_deref()
		--: returns(OfGitUpdateRef)
		return made({ "--no-deref" }, {})
	end
	function command.d(value)
		--: is(value, String)
		--: returns(OfGitUpdateRef)
		return made({ "-d", words.checked_text(value) }, {  })
	end
	function command.create_reflog()
		--: returns(OfGitUpdateRef)
		return made({ "--create-reflog" }, {})
	end
	function command.stdin()
		--: returns(OfGitUpdateRef)
		return made({ "--stdin" }, {})
	end
	function command.z()
		--: returns(OfGitUpdateRef)
		return made({ "-z" }, {})
	end
	function command.batch_updates()
		--: returns(OfGitUpdateRef)
		return made({ "--batch-updates" }, {})
	end
	M.update_ref = command
end

--: OfGitUpdateServerInfo = { is = "git update-server-info", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitUpdateServerInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitUpdateServerInfo)
		return { is = "git update-server-info", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitUpdateServerInfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "update-server-info" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitUpdateServerInfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitUpdateServerInfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitUpdateServerInfo)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfGitUpdateServerInfo)
		return made({ "--force" }, {})
	end
	function command.force_()
		--: returns(OfGitUpdateServerInfo)
		return made({ "--force" }, {})
	end
	M.update_server_info = command
end

--: OfGitUploadArchive = { is = "git upload-archive", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitUploadArchive, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitUploadArchive)
		return { is = "git upload-archive", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitUploadArchive))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "upload-archive" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitUploadArchive)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitUploadArchive)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitUploadArchive)
		return made({ words.checked_text(value) }, {})
	end
	M.upload_archive = command
end

--: OfGitUrlParse = { is = "git url-parse", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitUrlParse, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitUrlParse)
		return { is = "git url-parse", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitUrlParse))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "url-parse" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitUrlParse)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitUrlParse)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitUrlParse)
		return made({ words.checked_text(value) }, {})
	end
	function command.component(value)
		--: is(value, String)
		--: returns(OfGitUrlParse)
		return made({ "--component", words.checked_text(value) }, {  })
	end
	M.url_parse = command
end

--: OfGitVar = { is = "git var", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitVar, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitVar)
		return { is = "git var", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitVar))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "var" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitVar)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitVar)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitVar)
		return made({ words.checked_text(value) }, {})
	end
	function command.l()
		--: returns(OfGitVar)
		return made({ "-l" }, {})
	end
	M.var = command
end

--: OfGitVerifyCommit = { is = "git verify-commit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitVerifyCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitVerifyCommit)
		return { is = "git verify-commit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitVerifyCommit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "verify-commit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitVerifyCommit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitVerifyCommit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitVerifyCommit)
		return made({ words.checked_text(value) }, {})
	end
	function command.verbose()
		--: returns(OfGitVerifyCommit)
		return made({ "--verbose" }, {})
	end
	function command.raw_()
		--: returns(OfGitVerifyCommit)
		return made({ "--raw" }, {})
	end
	function command.verbose_()
		--: returns(OfGitVerifyCommit)
		return made({ "--verbose" }, {})
	end
	M.verify_commit = command
end

--: OfGitVerifyPack = { is = "git verify-pack", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitVerifyPack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitVerifyPack)
		return { is = "git verify-pack", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitVerifyPack))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "verify-pack" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitVerifyPack)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitVerifyPack)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitVerifyPack)
		return made({ words.checked_text(value) }, {})
	end
	function command.verbose()
		--: returns(OfGitVerifyPack)
		return made({ "--verbose" }, {})
	end
	function command.stat_only()
		--: returns(OfGitVerifyPack)
		return made({ "--stat-only" }, {})
	end
	function command.verbose_()
		--: returns(OfGitVerifyPack)
		return made({ "--verbose" }, {})
	end
	function command.stat_only_()
		--: returns(OfGitVerifyPack)
		return made({ "--stat-only" }, {})
	end
	M.verify_pack = command
end

--: OfGitVerifyTag = { is = "git verify-tag", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitVerifyTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitVerifyTag)
		return { is = "git verify-tag", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitVerifyTag))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "verify-tag" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitVerifyTag)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitVerifyTag)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitVerifyTag)
		return made({ words.checked_text(value) }, {})
	end
	function command.verbose()
		--: returns(OfGitVerifyTag)
		return made({ "--verbose" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfGitVerifyTag)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command.raw_()
		--: returns(OfGitVerifyTag)
		return made({ "--raw" }, {})
	end
	function command.verbose_()
		--: returns(OfGitVerifyTag)
		return made({ "--verbose" }, {})
	end
	M.verify_tag = command
end

--: OfGitVersion = { is = "git version", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitVersion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitVersion)
		return { is = "git version", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitVersion))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "version" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitVersion)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitVersion)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitVersion)
		return made({ words.checked_text(value) }, {})
	end
	function command.build_options()
		--: returns(OfGitVersion)
		return made({ "--build-options" }, {})
	end
	M.version = command
end

--: OfGitWhatchanged = { is = "git whatchanged", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitWhatchanged, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitWhatchanged)
		return { is = "git whatchanged", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitWhatchanged))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "whatchanged" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitWhatchanged)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitWhatchanged)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitWhatchanged)
		return made({ words.checked_text(value) }, {})
	end
	M.whatchanged = command
end

--: OfGitWorktree = { is = "git worktree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitWorktree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitWorktree)
		return { is = "git worktree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitWorktree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "worktree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitWorktree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitWorktree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitWorktree)
		return made({ words.checked_text(value) }, {})
	end
	function command.detach()
		--: returns(OfGitWorktree)
		return made({ "--detach" }, {})
	end
	function command.force()
		--: returns(OfGitWorktree)
		return made({ "--force" }, {})
	end
	function command.b(value)
		--: is(value, String)
		--: returns(OfGitWorktree)
		return made({ "-b", words.checked_text(value) }, {  })
	end
	function command.B(value)
		--: is(value, String)
		--: returns(OfGitWorktree)
		return made({ "-B", words.checked_text(value) }, {  })
	end
	function command.detach_()
		--: returns(OfGitWorktree)
		return made({ "--detach" }, {})
	end
	function command.checkout()
		--: returns(OfGitWorktree)
		return made({ "--checkout" }, {})
	end
	function command.no_checkout()
		--: returns(OfGitWorktree)
		return made({ "--no-checkout" }, {})
	end
	function command.guess_remote()
		--: returns(OfGitWorktree)
		return made({ "--guess-remote" }, {})
	end
	function command.no_guess_remote()
		--: returns(OfGitWorktree)
		return made({ "--no-guess-remote" }, {})
	end
	function command.relative_paths()
		--: returns(OfGitWorktree)
		return made({ "--relative-paths" }, {})
	end
	function command.no_relative_paths()
		--: returns(OfGitWorktree)
		return made({ "--no-relative-paths" }, {})
	end
	function command.track()
		--: returns(OfGitWorktree)
		return made({ "--track" }, {})
	end
	function command.no_track()
		--: returns(OfGitWorktree)
		return made({ "--no-track" }, {})
	end
	function command.lock()
		--: returns(OfGitWorktree)
		return made({ "--lock" }, {})
	end
	function command.dry_run()
		--: returns(OfGitWorktree)
		return made({ "--dry-run" }, {})
	end
	function command.orphan()
		--: returns(OfGitWorktree)
		return made({ "--orphan" }, {})
	end
	function command.porcelain()
		--: returns(OfGitWorktree)
		return made({ "--porcelain" }, {})
	end
	function command.z()
		--: returns(OfGitWorktree)
		return made({ "-z" }, {})
	end
	function command.quiet()
		--: returns(OfGitWorktree)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfGitWorktree)
		return made({ "--verbose" }, {})
	end
	function command.expire(value)
		--: is(value, String)
		--: returns(OfGitWorktree)
		return made({ "--expire", words.checked_text(value) }, {  })
	end
	function command.reason(value)
		--: is(value, String)
		--: returns(OfGitWorktree)
		return made({ "--reason", words.checked_text(value) }, {  })
	end
	M.worktree = command
end

--: OfGitWorktreeAdd = { is = "git worktree add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitWorktreeAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitWorktreeAdd)
		return { is = "git worktree add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitWorktreeAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "worktree", "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitWorktreeAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitWorktreeAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitWorktreeAdd)
		return made({ words.checked_text(value) }, {})
	end
	M.worktree_add = command
end

--: OfGitWorktreeRepair = { is = "git worktree repair", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitWorktreeRepair, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitWorktreeRepair)
		return { is = "git worktree repair", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitWorktreeRepair))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "worktree", "repair" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitWorktreeRepair)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitWorktreeRepair)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitWorktreeRepair)
		return made({ words.checked_text(value) }, {})
	end
	M.worktree_repair = command
end

--: OfGitWriteTree = { is = "git write-tree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGitWriteTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGitWriteTree)
		return { is = "git write-tree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGitWriteTree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("git", { "write-tree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGitWriteTree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGitWriteTree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGitWriteTree)
		return made({ words.checked_text(value) }, {})
	end
	function command.missing_ok()
		--: returns(OfGitWriteTree)
		return made({ "--missing-ok" }, {})
	end
	function command.prefix(value)
		--: is(value, String)
		--: returns(OfGitWriteTree)
		return made({ "--prefix=" .. words.checked_text(value) }, {  })
	end
	M.write_tree = command
end

return M
