-- Made by lua/commands/from_manuals/typed.lua from 169 sources, git.1 to git-write-tree.1. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfGit = { is = "git", words = List(String), places = List(Place) }
--: extends(OfGit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", {  }, list)
	 end
	--: is_function(command.call, { List(OfGit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGit })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfGit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfGit })
	function command.version_() return made({ "--version" }, {}) end
	--: is_function(command.version_, {  }, { OfGit })
	function command.help_() return made({ "--help" }, {}) end
	--: is_function(command.help_, {  }, { OfGit })
	function command.C(value) return made({ "-C", value.path }, { value }) end
	--: is_function(command.C, { Place }, { OfGit })
	function command.c(value) return made({ "-c", words.text(value) }, {  }) end
	--: is_function(command.c, { String }, { OfGit })
	function command.config_env(value) return made({ "--config-env=" .. words.text(value) }, {  }) end
	--: is_function(command.config_env, { String }, { OfGit })
	function command.exec_path(value) if value then return made({ "--exec-path=" .. value.path }, { value }) end return made({ "--exec-path" }, {}) end
	--: is_function(command.exec_path, { Optional(Place) }, { OfGit })
	function command.html_path() return made({ "--html-path" }, {}) end
	--: is_function(command.html_path, {  }, { OfGit })
	function command.man_path() return made({ "--man-path" }, {}) end
	--: is_function(command.man_path, {  }, { OfGit })
	function command.info_path() return made({ "--info-path" }, {}) end
	--: is_function(command.info_path, {  }, { OfGit })
	function command.paginate() return made({ "--paginate" }, {}) end
	--: is_function(command.paginate, {  }, { OfGit })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfGit })
	function command.git_dir(value) return made({ "--git-dir=" .. value.path }, { value }) end
	--: is_function(command.git_dir, { Place }, { OfGit })
	function command.work_tree(value) return made({ "--work-tree=" .. value.path }, { value }) end
	--: is_function(command.work_tree, { Place }, { OfGit })
	function command.namespace(value) return made({ "--namespace=" .. value.path }, { value }) end
	--: is_function(command.namespace, { Place }, { OfGit })
	function command.bare() return made({ "--bare" }, {}) end
	--: is_function(command.bare, {  }, { OfGit })
	function command.no_replace_objects() return made({ "--no-replace-objects" }, {}) end
	--: is_function(command.no_replace_objects, {  }, { OfGit })
	function command.no_lazy_fetch() return made({ "--no-lazy-fetch" }, {}) end
	--: is_function(command.no_lazy_fetch, {  }, { OfGit })
	function command.no_optional_locks() return made({ "--no-optional-locks" }, {}) end
	--: is_function(command.no_optional_locks, {  }, { OfGit })
	function command.no_advice() return made({ "--no-advice" }, {}) end
	--: is_function(command.no_advice, {  }, { OfGit })
	function command.literal_pathspecs() return made({ "--literal-pathspecs" }, {}) end
	--: is_function(command.literal_pathspecs, {  }, { OfGit })
	function command.glob_pathspecs() return made({ "--glob-pathspecs" }, {}) end
	--: is_function(command.glob_pathspecs, {  }, { OfGit })
	function command.noglob_pathspecs() return made({ "--noglob-pathspecs" }, {}) end
	--: is_function(command.noglob_pathspecs, {  }, { OfGit })
	function command.icase_pathspecs() return made({ "--icase-pathspecs" }, {}) end
	--: is_function(command.icase_pathspecs, {  }, { OfGit })
	function command.list_cmds(value) return made({ "--list-cmds=" .. words.text(value) }, {  }) end
	--: is_function(command.list_cmds, { String }, { OfGit })
	function command.attr_source(value) return made({ "--attr-source=" .. words.text(value) }, {  }) end
	--: is_function(command.attr_source, { String }, { OfGit })
	M.itself = command
end

--: OfGitAdd = { is = "git add", words = List(String), places = List(Place) }
--: extends(OfGitAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "add" }, list)
	 end
	--: is_function(command.call, { List(OfGitAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitAdd })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitAdd })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitAdd })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitAdd })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfGitAdd })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitAdd })
	function command.dry_run_() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run_, {  }, { OfGitAdd })
	function command.verbose_() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose_, {  }, { OfGitAdd })
	function command.force_() return made({ "--force" }, {}) end
	--: is_function(command.force_, {  }, { OfGitAdd })
	function command.sparse() return made({ "--sparse" }, {}) end
	--: is_function(command.sparse, {  }, { OfGitAdd })
	function command.interactive_() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive_, {  }, { OfGitAdd })
	function command.patch_() return made({ "--patch" }, {}) end
	--: is_function(command.patch_, {  }, { OfGitAdd })
	function command.unified(value) return made({ "--unified=" .. words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfGitAdd })
	function command.inter_hunk_context(value) return made({ "--inter-hunk-context=" .. words.number(value) }, {  }) end
	--: is_function(command.inter_hunk_context, { Number }, { OfGitAdd })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfGitAdd })
	function command.update() return made({ "--update" }, {}) end
	--: is_function(command.update, {  }, { OfGitAdd })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitAdd })
	function command.no_ignore_removal() return made({ "--no-ignore-removal" }, {}) end
	--: is_function(command.no_ignore_removal, {  }, { OfGitAdd })
	function command.no_all() return made({ "--no-all" }, {}) end
	--: is_function(command.no_all, {  }, { OfGitAdd })
	function command.ignore_removal() return made({ "--ignore-removal" }, {}) end
	--: is_function(command.ignore_removal, {  }, { OfGitAdd })
	function command.intent_to_add() return made({ "--intent-to-add" }, {}) end
	--: is_function(command.intent_to_add, {  }, { OfGitAdd })
	function command.refresh() return made({ "--refresh" }, {}) end
	--: is_function(command.refresh, {  }, { OfGitAdd })
	function command.ignore_errors() return made({ "--ignore-errors" }, {}) end
	--: is_function(command.ignore_errors, {  }, { OfGitAdd })
	function command.ignore_missing() return made({ "--ignore-missing" }, {}) end
	--: is_function(command.ignore_missing, {  }, { OfGitAdd })
	function command.no_warn_embedded_repo() return made({ "--no-warn-embedded-repo" }, {}) end
	--: is_function(command.no_warn_embedded_repo, {  }, { OfGitAdd })
	function command.renormalize() return made({ "--renormalize" }, {}) end
	--: is_function(command.renormalize, {  }, { OfGitAdd })
	function command.resolved() return made({ "--resolved" }, {}) end
	--: is_function(command.resolved, {  }, { OfGitAdd })
	function command.chmod(value) return made({ "--chmod=" .. words.text(value) }, {  }) end
	--: is_function(command.chmod, { String }, { OfGitAdd })
	function command.pathspec_from_file(value) return made({ "--pathspec-from-file=" .. value.path }, { value }) end
	--: is_function(command.pathspec_from_file, { Place }, { OfGitAdd })
	function command.pathspec_file_nul() return made({ "--pathspec-file-nul" }, {}) end
	--: is_function(command.pathspec_file_nul, {  }, { OfGitAdd })
	M.add = command
end

--: OfGitAm = { is = "git am", words = List(String), places = List(Place) }
--: extends(OfGitAm, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git am", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitAm })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "am" }, list)
	 end
	--: is_function(command.call, { List(OfGitAm) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitAm })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitAm })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitAm })
	function command.signoff() return made({ "--signoff" }, {}) end
	--: is_function(command.signoff, {  }, { OfGitAm })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfGitAm })
	function command.signoff_() return made({ "--signoff" }, {}) end
	--: is_function(command.signoff_, {  }, { OfGitAm })
	function command.keep_() return made({ "--keep" }, {}) end
	--: is_function(command.keep_, {  }, { OfGitAm })
	function command.keep_non_patch() return made({ "--keep-non-patch" }, {}) end
	--: is_function(command.keep_non_patch, {  }, { OfGitAm })
	function command.keep_cr() return made({ "--keep-cr" }, {}) end
	--: is_function(command.keep_cr, {  }, { OfGitAm })
	function command.no_keep_cr() return made({ "--no-keep-cr" }, {}) end
	--: is_function(command.no_keep_cr, {  }, { OfGitAm })
	function command.scissors() return made({ "--scissors" }, {}) end
	--: is_function(command.scissors, {  }, { OfGitAm })
	function command.no_scissors() return made({ "--no-scissors" }, {}) end
	--: is_function(command.no_scissors, {  }, { OfGitAm })
	function command.quoted_cr(value) return made({ "--quoted-cr=" .. words.text(value) }, {  }) end
	--: is_function(command.quoted_cr, { String }, { OfGitAm })
	function command.empty(value) return made({ "--empty=" .. value }, {  }) end
	--: is_function(command.empty, { OneOf("drop", "keep", "stop") }, { OfGitAm })
	function command.message_id() return made({ "--message-id" }, {}) end
	--: is_function(command.message_id, {  }, { OfGitAm })
	function command.no_message_id() return made({ "--no-message-id" }, {}) end
	--: is_function(command.no_message_id, {  }, { OfGitAm })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitAm })
	function command.utf8() return made({ "--utf8" }, {}) end
	--: is_function(command.utf8, {  }, { OfGitAm })
	function command.no_utf8() return made({ "--no-utf8" }, {}) end
	--: is_function(command.no_utf8, {  }, { OfGitAm })
	function command._3way() return made({ "--3way" }, {}) end
	--: is_function(command._3way, {  }, { OfGitAm })
	function command.no_3way() return made({ "--no-3way" }, {}) end
	--: is_function(command.no_3way, {  }, { OfGitAm })
	function command.rerere_autoupdate() return made({ "--rerere-autoupdate" }, {}) end
	--: is_function(command.rerere_autoupdate, {  }, { OfGitAm })
	function command.no_rerere_autoupdate() return made({ "--no-rerere-autoupdate" }, {}) end
	--: is_function(command.no_rerere_autoupdate, {  }, { OfGitAm })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfGitAm })
	function command.ignore_whitespace() return made({ "--ignore-whitespace" }, {}) end
	--: is_function(command.ignore_whitespace, {  }, { OfGitAm })
	function command.whitespace(value) return made({ "--whitespace=" .. words.text(value) }, {  }) end
	--: is_function(command.whitespace, { String }, { OfGitAm })
	function command.directory(value) return made({ "--directory=" .. value.path }, { value }) end
	--: is_function(command.directory, { Place }, { OfGitAm })
	function command.exclude(value) return made({ "--exclude=" .. value.path }, { value }) end
	--: is_function(command.exclude, { Place }, { OfGitAm })
	function command.include(value) return made({ "--include=" .. value.path }, { value }) end
	--: is_function(command.include, { Place }, { OfGitAm })
	function command.reject() return made({ "--reject" }, {}) end
	--: is_function(command.reject, {  }, { OfGitAm })
	function command.patch_format() return made({ "--patch-format" }, {}) end
	--: is_function(command.patch_format, {  }, { OfGitAm })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfGitAm })
	function command.verify() return made({ "--verify" }, {}) end
	--: is_function(command.verify, {  }, { OfGitAm })
	function command.no_verify() return made({ "--no-verify" }, {}) end
	--: is_function(command.no_verify, {  }, { OfGitAm })
	function command.committer_date_is_author_date() return made({ "--committer-date-is-author-date" }, {}) end
	--: is_function(command.committer_date_is_author_date, {  }, { OfGitAm })
	function command.ignore_date() return made({ "--ignore-date" }, {}) end
	--: is_function(command.ignore_date, {  }, { OfGitAm })
	function command.skip() return made({ "--skip" }, {}) end
	--: is_function(command.skip, {  }, { OfGitAm })
	function command.gpg_sign(value) if value then return made({ "--gpg-sign=" .. words.text(value) }, {  }) end return made({ "--gpg-sign" }, {}) end
	--: is_function(command.gpg_sign, { Optional(String) }, { OfGitAm })
	function command.no_gpg_sign() return made({ "--no-gpg-sign" }, {}) end
	--: is_function(command.no_gpg_sign, {  }, { OfGitAm })
	function command.continue() return made({ "--continue" }, {}) end
	--: is_function(command.continue, {  }, { OfGitAm })
	function command.resolved() return made({ "--resolved" }, {}) end
	--: is_function(command.resolved, {  }, { OfGitAm })
	function command.resolvemsg(value) return made({ "--resolvemsg=" .. words.text(value) }, {  }) end
	--: is_function(command.resolvemsg, { String }, { OfGitAm })
	function command.abort() return made({ "--abort" }, {}) end
	--: is_function(command.abort, {  }, { OfGitAm })
	function command.quit() return made({ "--quit" }, {}) end
	--: is_function(command.quit, {  }, { OfGitAm })
	function command.retry() return made({ "--retry" }, {}) end
	--: is_function(command.retry, {  }, { OfGitAm })
	function command.show_current_patch(value) if value then return made({ "--show-current-patch=" .. value }, {  }) end return made({ "--show-current-patch" }, {}) end
	--: is_function(command.show_current_patch, { Optional(OneOf("diff", "raw")) }, { OfGitAm })
	function command.allow_empty() return made({ "--allow-empty" }, {}) end
	--: is_function(command.allow_empty, {  }, { OfGitAm })
	M.am = command
end

--: OfGitAnnotate = { is = "git annotate", words = List(String), places = List(Place) }
--: extends(OfGitAnnotate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git annotate", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitAnnotate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "annotate" }, list)
	 end
	--: is_function(command.call, { List(OfGitAnnotate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitAnnotate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitAnnotate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitAnnotate })
	function command.b() return made({ "-b" }, {}) end
	--: is_function(command.b, {  }, { OfGitAnnotate })
	function command.root() return made({ "--root" }, {}) end
	--: is_function(command.root, {  }, { OfGitAnnotate })
	function command.show_stats() return made({ "--show-stats" }, {}) end
	--: is_function(command.show_stats, {  }, { OfGitAnnotate })
	function command.L(value) return made({ "-L", words.text(value) }, {  }) end
	--: is_function(command.L, { String }, { OfGitAnnotate })
	function command.L_(value) return made({ "-L", words.text(value) }, {  }) end
	--: is_function(command.L_, { String }, { OfGitAnnotate })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfGitAnnotate })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfGitAnnotate })
	function command.S(value) return made({ "-S", value.path }, { value }) end
	--: is_function(command.S, { Place }, { OfGitAnnotate })
	function command.reverse(value) return made({ "--reverse", words.text(value) }, {  }) end
	--: is_function(command.reverse, { String }, { OfGitAnnotate })
	function command.first_parent() return made({ "--first-parent" }, {}) end
	--: is_function(command.first_parent, {  }, { OfGitAnnotate })
	function command.porcelain() return made({ "--porcelain" }, {}) end
	--: is_function(command.porcelain, {  }, { OfGitAnnotate })
	function command.line_porcelain() return made({ "--line-porcelain" }, {}) end
	--: is_function(command.line_porcelain, {  }, { OfGitAnnotate })
	function command.incremental() return made({ "--incremental" }, {}) end
	--: is_function(command.incremental, {  }, { OfGitAnnotate })
	function command.encoding(value) return made({ "--encoding=" .. words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfGitAnnotate })
	function command.contents(value) return made({ "--contents", value.path }, { value }) end
	--: is_function(command.contents, { Place }, { OfGitAnnotate })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfGitAnnotate })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitAnnotate })
	function command.no_progress() return made({ "--no-progress" }, {}) end
	--: is_function(command.no_progress, {  }, { OfGitAnnotate })
	function command.M(value) if value then return made({ "-M" .. words.number(value) }, {  }) end return made({ "-M" }, {}) end
	--: is_function(command.M, { Optional(Number) }, { OfGitAnnotate })
	function command.C(value) if value then return made({ "-C" .. words.number(value) }, {  }) end return made({ "-C" }, {}) end
	--: is_function(command.C, { Optional(Number) }, { OfGitAnnotate })
	function command.ignore_rev(value) return made({ "--ignore-rev", words.text(value) }, {  }) end
	--: is_function(command.ignore_rev, { String }, { OfGitAnnotate })
	function command.ignore_revs_file(value) return made({ "--ignore-revs-file", value.path }, { value }) end
	--: is_function(command.ignore_revs_file, { Place }, { OfGitAnnotate })
	function command.color_lines() return made({ "--color-lines" }, {}) end
	--: is_function(command.color_lines, {  }, { OfGitAnnotate })
	function command.color_by_age() return made({ "--color-by-age" }, {}) end
	--: is_function(command.color_by_age, {  }, { OfGitAnnotate })
	function command.h() return made({ "-h" }, {}) end
	--: is_function(command.h, {  }, { OfGitAnnotate })
	M.annotate = command
end

--: OfGitApply = { is = "git apply", words = List(String), places = List(Place) }
--: extends(OfGitApply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git apply", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitApply })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "apply" }, list)
	 end
	--: is_function(command.call, { List(OfGitApply) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitApply })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitApply })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitApply })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfGitApply })
	function command.numstat() return made({ "--numstat" }, {}) end
	--: is_function(command.numstat, {  }, { OfGitApply })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfGitApply })
	function command.check() return made({ "--check" }, {}) end
	--: is_function(command.check, {  }, { OfGitApply })
	function command.index() return made({ "--index" }, {}) end
	--: is_function(command.index, {  }, { OfGitApply })
	function command.cached() return made({ "--cached" }, {}) end
	--: is_function(command.cached, {  }, { OfGitApply })
	function command.intent_to_add() return made({ "--intent-to-add" }, {}) end
	--: is_function(command.intent_to_add, {  }, { OfGitApply })
	function command._3way() return made({ "--3way" }, {}) end
	--: is_function(command._3way, {  }, { OfGitApply })
	function command.ours() return made({ "--ours" }, {}) end
	--: is_function(command.ours, {  }, { OfGitApply })
	function command.theirs() return made({ "--theirs" }, {}) end
	--: is_function(command.theirs, {  }, { OfGitApply })
	function command.union() return made({ "--union" }, {}) end
	--: is_function(command.union, {  }, { OfGitApply })
	function command.build_fake_ancestor(value) return made({ "--build-fake-ancestor=" .. value.path }, { value }) end
	--: is_function(command.build_fake_ancestor, { Place }, { OfGitApply })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfGitApply })
	function command.reject() return made({ "--reject" }, {}) end
	--: is_function(command.reject, {  }, { OfGitApply })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitApply })
	function command.p(value) return made({ "-p" .. words.number(value) }, {  }) end
	--: is_function(command.p, { Number }, { OfGitApply })
	function command.C(value) return made({ "-C" .. words.number(value) }, {  }) end
	--: is_function(command.C, { Number }, { OfGitApply })
	function command.unidiff_zero() return made({ "--unidiff-zero" }, {}) end
	--: is_function(command.unidiff_zero, {  }, { OfGitApply })
	function command.apply() return made({ "--apply" }, {}) end
	--: is_function(command.apply, {  }, { OfGitApply })
	function command.no_add() return made({ "--no-add" }, {}) end
	--: is_function(command.no_add, {  }, { OfGitApply })
	function command.allow_binary_replacement() return made({ "--allow-binary-replacement" }, {}) end
	--: is_function(command.allow_binary_replacement, {  }, { OfGitApply })
	function command.binary() return made({ "--binary" }, {}) end
	--: is_function(command.binary, {  }, { OfGitApply })
	function command.exclude(value) return made({ "--exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfGitApply })
	function command.include(value) return made({ "--include=" .. words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfGitApply })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfGitApply })
	function command.ignore_whitespace() return made({ "--ignore-whitespace" }, {}) end
	--: is_function(command.ignore_whitespace, {  }, { OfGitApply })
	function command.whitespace(value) return made({ "--whitespace=" .. words.text(value) }, {  }) end
	--: is_function(command.whitespace, { String }, { OfGitApply })
	function command.inaccurate_eof() return made({ "--inaccurate-eof" }, {}) end
	--: is_function(command.inaccurate_eof, {  }, { OfGitApply })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitApply })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitApply })
	function command.recount() return made({ "--recount" }, {}) end
	--: is_function(command.recount, {  }, { OfGitApply })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfGitApply })
	function command.unsafe_paths() return made({ "--unsafe-paths" }, {}) end
	--: is_function(command.unsafe_paths, {  }, { OfGitApply })
	function command.allow_empty() return made({ "--allow-empty" }, {}) end
	--: is_function(command.allow_empty, {  }, { OfGitApply })
	M.apply = command
end

--: OfGitArchimport = { is = "git archimport", words = List(String), places = List(Place) }
--: extends(OfGitArchimport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git archimport", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitArchimport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "archimport" }, list)
	 end
	--: is_function(command.call, { List(OfGitArchimport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitArchimport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitArchimport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitArchimport })
	function command.h() return made({ "-h" }, {}) end
	--: is_function(command.h, {  }, { OfGitArchimport })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfGitArchimport })
	function command.T() return made({ "-T" }, {}) end
	--: is_function(command.T, {  }, { OfGitArchimport })
	function command.f() return made({ "-f" }, {}) end
	--: is_function(command.f, {  }, { OfGitArchimport })
	function command.o() return made({ "-o" }, {}) end
	--: is_function(command.o, {  }, { OfGitArchimport })
	function command.D(value) return made({ "-D", words.text(value) }, {  }) end
	--: is_function(command.D, { String }, { OfGitArchimport })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGitArchimport })
	function command.t(value) return made({ "-t", words.text(value) }, {  }) end
	--: is_function(command.t, { String }, { OfGitArchimport })
	M.archimport = command
end

--: OfGitArchive = { is = "git archive", words = List(String), places = List(Place) }
--: extends(OfGitArchive, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git archive", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitArchive })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "archive" }, list)
	 end
	--: is_function(command.call, { List(OfGitArchive) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitArchive })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitArchive })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitArchive })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfGitArchive })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfGitArchive })
	function command.list_() return made({ "--list" }, {}) end
	--: is_function(command.list_, {  }, { OfGitArchive })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitArchive })
	function command.prefix(value) return made({ "--prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.prefix, { String }, { OfGitArchive })
	function command.output(value) return made({ "--output=" .. value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfGitArchive })
	function command.add_file(value) return made({ "--add-file=" .. value.path }, { value }) end
	--: is_function(command.add_file, { Place }, { OfGitArchive })
	function command.add_virtual_file(value) return made({ "--add-virtual-file=" .. words.text(value) }, {  }) end
	--: is_function(command.add_virtual_file, { String }, { OfGitArchive })
	function command.worktree_attributes() return made({ "--worktree-attributes" }, {}) end
	--: is_function(command.worktree_attributes, {  }, { OfGitArchive })
	function command.mtime(value) return made({ "--mtime=" .. words.text(value) }, {  }) end
	--: is_function(command.mtime, { String }, { OfGitArchive })
	function command.remote(value) return made({ "--remote=" .. words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfGitArchive })
	function command.exec(value) return made({ "--exec=" .. words.text(value) }, {  }) end
	--: is_function(command.exec, { String }, { OfGitArchive })
	M.archive = command
end

--: OfGitBackfill = { is = "git backfill", words = List(String), places = List(Place) }
--: extends(OfGitBackfill, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git backfill", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitBackfill })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "backfill" }, list)
	 end
	--: is_function(command.call, { List(OfGitBackfill) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitBackfill })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitBackfill })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitBackfill })
	function command.min_batch_size(value) return made({ "--min-batch-size=" .. words.number(value) }, {  }) end
	--: is_function(command.min_batch_size, { Number }, { OfGitBackfill })
	function command.sparse() return made({ "--sparse" }, {}) end
	--: is_function(command.sparse, {  }, { OfGitBackfill })
	function command.no_sparse() return made({ "--no-sparse" }, {}) end
	--: is_function(command.no_sparse, {  }, { OfGitBackfill })
	function command.include_edges() return made({ "--include-edges" }, {}) end
	--: is_function(command.include_edges, {  }, { OfGitBackfill })
	function command.no_include_edges() return made({ "--no-include-edges" }, {}) end
	--: is_function(command.no_include_edges, {  }, { OfGitBackfill })
	M.backfill = command
end

--: OfGitBisect = { is = "git bisect", words = List(String), places = List(Place) }
--: extends(OfGitBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git bisect", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitBisect })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "bisect" }, list)
	 end
	--: is_function(command.call, { List(OfGitBisect) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitBisect })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitBisect })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitBisect })
	function command.term_(value) return made({ "--term-" .. value }, {  }) end
	--: is_function(command.term_, { OneOf("bad", "new") }, { OfGitBisect })
	function command.no_checkout() return made({ "--no-checkout" }, {}) end
	--: is_function(command.no_checkout, {  }, { OfGitBisect })
	function command.first_parent() return made({ "--first-parent" }, {}) end
	--: is_function(command.first_parent, {  }, { OfGitBisect })
	function command.reset_when_found(value) if value then return made({ "--reset-when-found=" .. words.text(value) }, {  }) end return made({ "--reset-when-found" }, {}) end
	--: is_function(command.reset_when_found, { Optional(String) }, { OfGitBisect })
	M.bisect = command
end

--: OfGitBlame = { is = "git blame", words = List(String), places = List(Place) }
--: extends(OfGitBlame, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git blame", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitBlame })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "blame" }, list)
	 end
	--: is_function(command.call, { List(OfGitBlame) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitBlame })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitBlame })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitBlame })
	function command.b() return made({ "-b" }, {}) end
	--: is_function(command.b, {  }, { OfGitBlame })
	function command.root() return made({ "--root" }, {}) end
	--: is_function(command.root, {  }, { OfGitBlame })
	function command.show_stats() return made({ "--show-stats" }, {}) end
	--: is_function(command.show_stats, {  }, { OfGitBlame })
	function command.L(value) return made({ "-L", words.text(value) }, {  }) end
	--: is_function(command.L, { String }, { OfGitBlame })
	function command.L_(value) return made({ "-L", words.text(value) }, {  }) end
	--: is_function(command.L_, { String }, { OfGitBlame })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfGitBlame })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfGitBlame })
	function command.S(value) return made({ "-S", value.path }, { value }) end
	--: is_function(command.S, { Place }, { OfGitBlame })
	function command.reverse(value) return made({ "--reverse", words.text(value) }, {  }) end
	--: is_function(command.reverse, { String }, { OfGitBlame })
	function command.first_parent() return made({ "--first-parent" }, {}) end
	--: is_function(command.first_parent, {  }, { OfGitBlame })
	function command.porcelain() return made({ "--porcelain" }, {}) end
	--: is_function(command.porcelain, {  }, { OfGitBlame })
	function command.line_porcelain() return made({ "--line-porcelain" }, {}) end
	--: is_function(command.line_porcelain, {  }, { OfGitBlame })
	function command.incremental() return made({ "--incremental" }, {}) end
	--: is_function(command.incremental, {  }, { OfGitBlame })
	function command.encoding(value) return made({ "--encoding=" .. words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfGitBlame })
	function command.contents(value) return made({ "--contents", value.path }, { value }) end
	--: is_function(command.contents, { Place }, { OfGitBlame })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfGitBlame })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitBlame })
	function command.no_progress() return made({ "--no-progress" }, {}) end
	--: is_function(command.no_progress, {  }, { OfGitBlame })
	function command.M(value) if value then return made({ "-M" .. words.number(value) }, {  }) end return made({ "-M" }, {}) end
	--: is_function(command.M, { Optional(Number) }, { OfGitBlame })
	function command.C(value) if value then return made({ "-C" .. words.number(value) }, {  }) end return made({ "-C" }, {}) end
	--: is_function(command.C, { Optional(Number) }, { OfGitBlame })
	function command.ignore_rev(value) return made({ "--ignore-rev", words.text(value) }, {  }) end
	--: is_function(command.ignore_rev, { String }, { OfGitBlame })
	function command.ignore_revs_file(value) return made({ "--ignore-revs-file", value.path }, { value }) end
	--: is_function(command.ignore_revs_file, { Place }, { OfGitBlame })
	function command.color_lines() return made({ "--color-lines" }, {}) end
	--: is_function(command.color_lines, {  }, { OfGitBlame })
	function command.color_by_age() return made({ "--color-by-age" }, {}) end
	--: is_function(command.color_by_age, {  }, { OfGitBlame })
	function command.h() return made({ "-h" }, {}) end
	--: is_function(command.h, {  }, { OfGitBlame })
	function command.c() return made({ "-c" }, {}) end
	--: is_function(command.c, {  }, { OfGitBlame })
	function command.score_debug() return made({ "--score-debug" }, {}) end
	--: is_function(command.score_debug, {  }, { OfGitBlame })
	function command.show_name() return made({ "--show-name" }, {}) end
	--: is_function(command.show_name, {  }, { OfGitBlame })
	function command.show_number() return made({ "--show-number" }, {}) end
	--: is_function(command.show_number, {  }, { OfGitBlame })
	function command.s() return made({ "-s" }, {}) end
	--: is_function(command.s, {  }, { OfGitBlame })
	function command.show_email() return made({ "--show-email" }, {}) end
	--: is_function(command.show_email, {  }, { OfGitBlame })
	function command.w() return made({ "-w" }, {}) end
	--: is_function(command.w, {  }, { OfGitBlame })
	function command.diff_algorithm(value) return made({ "--diff-algorithm=" .. value }, {  }) end
	--: is_function(command.diff_algorithm, { OneOf("patience", "minimal", "histogram", "myers") }, { OfGitBlame })
	function command.abbrev(value) return made({ "--abbrev=" .. words.number(value) }, {  }) end
	--: is_function(command.abbrev, { Number }, { OfGitBlame })
	M.blame = command
end

--: OfGitBranch = { is = "git branch", words = List(String), places = List(Place) }
--: extends(OfGitBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git branch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitBranch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "branch" }, list)
	 end
	--: is_function(command.call, { List(OfGitBranch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitBranch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitBranch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitBranch })
	function command.track(value) if value then return made({ "--track=" .. value }, {  }) end return made({ "--track" }, {}) end
	--: is_function(command.track, { Optional(OneOf("direct", "inherit")) }, { OfGitBranch })
	function command.set_upstream_to(value) return made({ "--set-upstream-to=" .. words.text(value) }, {  }) end
	--: is_function(command.set_upstream_to, { String }, { OfGitBranch })
	function command.delete() return made({ "--delete" }, {}) end
	--: is_function(command.delete, {  }, { OfGitBranch })
	function command.D() return made({ "-D" }, {}) end
	--: is_function(command.D, {  }, { OfGitBranch })
	function command.create_reflog() return made({ "--create-reflog" }, {}) end
	--: is_function(command.create_reflog, {  }, { OfGitBranch })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitBranch })
	function command.move() return made({ "--move" }, {}) end
	--: is_function(command.move, {  }, { OfGitBranch })
	function command.M() return made({ "-M" }, {}) end
	--: is_function(command.M, {  }, { OfGitBranch })
	function command.copy() return made({ "--copy" }, {}) end
	--: is_function(command.copy, {  }, { OfGitBranch })
	function command.C() return made({ "-C" }, {}) end
	--: is_function(command.C, {  }, { OfGitBranch })
	function command.color(value) if value then return made({ "--color=" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfGitBranch })
	function command.no_color() return made({ "--no-color" }, {}) end
	--: is_function(command.no_color, {  }, { OfGitBranch })
	function command.ignore_case() return made({ "--ignore-case" }, {}) end
	--: is_function(command.ignore_case, {  }, { OfGitBranch })
	function command.omit_empty() return made({ "--omit-empty" }, {}) end
	--: is_function(command.omit_empty, {  }, { OfGitBranch })
	function command.column(value) if value then return made({ "--column=" .. words.text(value) }, {  }) end return made({ "--column" }, {}) end
	--: is_function(command.column, { Optional(String) }, { OfGitBranch })
	function command.no_column() return made({ "--no-column" }, {}) end
	--: is_function(command.no_column, {  }, { OfGitBranch })
	function command.sort(value) return made({ "--sort=" .. words.text(value) }, {  }) end
	--: is_function(command.sort, { String }, { OfGitBranch })
	function command.remotes() return made({ "--remotes" }, {}) end
	--: is_function(command.remotes, {  }, { OfGitBranch })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitBranch })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfGitBranch })
	function command.show_current() return made({ "--show-current" }, {}) end
	--: is_function(command.show_current, {  }, { OfGitBranch })
	function command.delete_merged(value) return made({ "--delete-merged", words.text(value) }, {  }) end
	--: is_function(command.delete_merged, { String }, { OfGitBranch })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitBranch })
	function command.vv() return made({ "-vv" }, {}) end
	--: is_function(command.vv, {  }, { OfGitBranch })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitBranch })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitBranch })
	function command.abbrev(value) return made({ "--abbrev=" .. words.number(value) }, {  }) end
	--: is_function(command.abbrev, { Number }, { OfGitBranch })
	function command.no_abbrev() return made({ "--no-abbrev" }, {}) end
	--: is_function(command.no_abbrev, {  }, { OfGitBranch })
	function command.track_(value) if value then return made({ "--track=" .. value }, {  }) end return made({ "--track" }, {}) end
	--: is_function(command.track_, { Optional(OneOf("direct", "inherit")) }, { OfGitBranch })
	function command.no_track() return made({ "--no-track" }, {}) end
	--: is_function(command.no_track, {  }, { OfGitBranch })
	function command.recurse_submodules() return made({ "--recurse-submodules" }, {}) end
	--: is_function(command.recurse_submodules, {  }, { OfGitBranch })
	function command.set_upstream() return made({ "--set-upstream" }, {}) end
	--: is_function(command.set_upstream, {  }, { OfGitBranch })
	function command.set_upstream_to_(value) return made({ "--set-upstream-to=" .. words.text(value) }, {  }) end
	--: is_function(command.set_upstream_to_, { String }, { OfGitBranch })
	function command.unset_upstream() return made({ "--unset-upstream" }, {}) end
	--: is_function(command.unset_upstream, {  }, { OfGitBranch })
	function command.edit_description() return made({ "--edit-description" }, {}) end
	--: is_function(command.edit_description, {  }, { OfGitBranch })
	function command.contains(value) if value then return made({ "--contains", words.text(value) }, {  }) end return made({ "--contains" }, {}) end
	--: is_function(command.contains, { Optional(String) }, { OfGitBranch })
	function command.no_contains(value) if value then return made({ "--no-contains", words.text(value) }, {  }) end return made({ "--no-contains" }, {}) end
	--: is_function(command.no_contains, { Optional(String) }, { OfGitBranch })
	function command.merged(value) if value then return made({ "--merged", words.text(value) }, {  }) end return made({ "--merged" }, {}) end
	--: is_function(command.merged, { Optional(String) }, { OfGitBranch })
	function command.no_merged(value) if value then return made({ "--no-merged", words.text(value) }, {  }) end return made({ "--no-merged" }, {}) end
	--: is_function(command.no_merged, { Optional(String) }, { OfGitBranch })
	function command.forked(value) return made({ "--forked", words.text(value) }, {  }) end
	--: is_function(command.forked, { String }, { OfGitBranch })
	function command.points_at(value) return made({ "--points-at", words.text(value) }, {  }) end
	--: is_function(command.points_at, { String }, { OfGitBranch })
	function command.format(value) return made({ "--format", words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfGitBranch })
	M.branch = command
end

--: OfGitBugreport = { is = "git bugreport", words = List(String), places = List(Place) }
--: extends(OfGitBugreport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git bugreport", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitBugreport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "bugreport" }, list)
	 end
	--: is_function(command.call, { List(OfGitBugreport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitBugreport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitBugreport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitBugreport })
	function command.output_directory() return made({ "--output-directory" }, {}) end
	--: is_function(command.output_directory, {  }, { OfGitBugreport })
	function command.output_directory_(value) return made({ "--output-directory", value.path }, { value }) end
	--: is_function(command.output_directory_, { Place }, { OfGitBugreport })
	function command.suffix(value) return made({ "--suffix", words.text(value) }, {  }) end
	--: is_function(command.suffix, { String }, { OfGitBugreport })
	function command.no_suffix() return made({ "--no-suffix" }, {}) end
	--: is_function(command.no_suffix, {  }, { OfGitBugreport })
	function command.no_diagnose() return made({ "--no-diagnose" }, {}) end
	--: is_function(command.no_diagnose, {  }, { OfGitBugreport })
	function command.diagnose(value) if value then return made({ "--diagnose=" .. words.text(value) }, {  }) end return made({ "--diagnose" }, {}) end
	--: is_function(command.diagnose, { Optional(String) }, { OfGitBugreport })
	M.bugreport = command
end

--: OfGitBundle = { is = "git bundle", words = List(String), places = List(Place) }
--: extends(OfGitBundle, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git bundle", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitBundle })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "bundle" }, list)
	 end
	--: is_function(command.call, { List(OfGitBundle) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitBundle })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitBundle })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitBundle })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitBundle })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitBundle })
	function command.version(value) return made({ "--version=" .. words.text(value) }, {  }) end
	--: is_function(command.version, { String }, { OfGitBundle })
	function command.quiet_() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet_, {  }, { OfGitBundle })
	M.bundle = command
end

--: OfGitCatFile = { is = "git cat-file", words = List(String), places = List(Place) }
--: extends(OfGitCatFile, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git cat-file", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCatFile })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "cat-file" }, list)
	 end
	--: is_function(command.call, { List(OfGitCatFile) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCatFile })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCatFile })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCatFile })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfGitCatFile })
	function command.s() return made({ "-s" }, {}) end
	--: is_function(command.s, {  }, { OfGitCatFile })
	function command.e() return made({ "-e" }, {}) end
	--: is_function(command.e, {  }, { OfGitCatFile })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfGitCatFile })
	function command.mailmap() return made({ "--mailmap" }, {}) end
	--: is_function(command.mailmap, {  }, { OfGitCatFile })
	function command.no_mailmap() return made({ "--no-mailmap" }, {}) end
	--: is_function(command.no_mailmap, {  }, { OfGitCatFile })
	function command.use_mailmap() return made({ "--use-mailmap" }, {}) end
	--: is_function(command.use_mailmap, {  }, { OfGitCatFile })
	function command.no_use_mailmap() return made({ "--no-use-mailmap" }, {}) end
	--: is_function(command.no_use_mailmap, {  }, { OfGitCatFile })
	function command.textconv() return made({ "--textconv" }, {}) end
	--: is_function(command.textconv, {  }, { OfGitCatFile })
	function command.filters() return made({ "--filters" }, {}) end
	--: is_function(command.filters, {  }, { OfGitCatFile })
	function command.filter(value) return made({ "--filter=" .. words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfGitCatFile })
	function command.no_filter() return made({ "--no-filter" }, {}) end
	--: is_function(command.no_filter, {  }, { OfGitCatFile })
	function command.path_(value) return made({ "--path=" .. value.path }, { value }) end
	--: is_function(command.path_, { Place }, { OfGitCatFile })
	function command.batch() return made({ "--batch" }, {}) end
	--: is_function(command.batch, {  }, { OfGitCatFile })
	function command.batch_(value) return made({ "--batch=" .. words.text(value) }, {  }) end
	--: is_function(command.batch_, { String }, { OfGitCatFile })
	function command.batch_check() return made({ "--batch-check" }, {}) end
	--: is_function(command.batch_check, {  }, { OfGitCatFile })
	function command.batch_check_(value) return made({ "--batch-check=" .. words.text(value) }, {  }) end
	--: is_function(command.batch_check_, { String }, { OfGitCatFile })
	function command.batch_command() return made({ "--batch-command" }, {}) end
	--: is_function(command.batch_command, {  }, { OfGitCatFile })
	function command.batch_command_(value) return made({ "--batch-command=" .. words.text(value) }, {  }) end
	--: is_function(command.batch_command_, { String }, { OfGitCatFile })
	function command.batch_all_objects() return made({ "--batch-all-objects" }, {}) end
	--: is_function(command.batch_all_objects, {  }, { OfGitCatFile })
	function command.buffer() return made({ "--buffer" }, {}) end
	--: is_function(command.buffer, {  }, { OfGitCatFile })
	function command.unordered() return made({ "--unordered" }, {}) end
	--: is_function(command.unordered, {  }, { OfGitCatFile })
	function command.follow_symlinks() return made({ "--follow-symlinks" }, {}) end
	--: is_function(command.follow_symlinks, {  }, { OfGitCatFile })
	function command.Z() return made({ "-Z" }, {}) end
	--: is_function(command.Z, {  }, { OfGitCatFile })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitCatFile })
	M.cat_file = command
end

--: OfGitCheckAttr = { is = "git check-attr", words = List(String), places = List(Place) }
--: extends(OfGitCheckAttr, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git check-attr", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCheckAttr })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "check-attr" }, list)
	 end
	--: is_function(command.call, { List(OfGitCheckAttr) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCheckAttr })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCheckAttr })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCheckAttr })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitCheckAttr })
	function command.all_() return made({ "--all" }, {}) end
	--: is_function(command.all_, {  }, { OfGitCheckAttr })
	function command.cached() return made({ "--cached" }, {}) end
	--: is_function(command.cached, {  }, { OfGitCheckAttr })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitCheckAttr })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitCheckAttr })
	function command.source(value) return made({ "--source=" .. words.text(value) }, {  }) end
	--: is_function(command.source, { String }, { OfGitCheckAttr })
	M.check_attr = command
end

--: OfGitCheckIgnore = { is = "git check-ignore", words = List(String), places = List(Place) }
--: extends(OfGitCheckIgnore, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git check-ignore", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCheckIgnore })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "check-ignore" }, list)
	 end
	--: is_function(command.call, { List(OfGitCheckIgnore) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCheckIgnore })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCheckIgnore })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCheckIgnore })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitCheckIgnore })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitCheckIgnore })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitCheckIgnore })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitCheckIgnore })
	function command.non_matching() return made({ "--non-matching" }, {}) end
	--: is_function(command.non_matching, {  }, { OfGitCheckIgnore })
	function command.no_index() return made({ "--no-index" }, {}) end
	--: is_function(command.no_index, {  }, { OfGitCheckIgnore })
	M.check_ignore = command
end

--: OfGitCheckMailmap = { is = "git check-mailmap", words = List(String), places = List(Place) }
--: extends(OfGitCheckMailmap, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git check-mailmap", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCheckMailmap })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "check-mailmap" }, list)
	 end
	--: is_function(command.call, { List(OfGitCheckMailmap) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCheckMailmap })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCheckMailmap })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCheckMailmap })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitCheckMailmap })
	function command.mailmap_file(value) return made({ "--mailmap-file=" .. value.path }, { value }) end
	--: is_function(command.mailmap_file, { Place }, { OfGitCheckMailmap })
	function command.mailmap_blob(value) return made({ "--mailmap-blob=" .. words.text(value) }, {  }) end
	--: is_function(command.mailmap_blob, { String }, { OfGitCheckMailmap })
	M.check_mailmap = command
end

--: OfGitCheckRefFormat = { is = "git check-ref-format", words = List(String), places = List(Place) }
--: extends(OfGitCheckRefFormat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git check-ref-format", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCheckRefFormat })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "check-ref-format" }, list)
	 end
	--: is_function(command.call, { List(OfGitCheckRefFormat) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCheckRefFormat })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCheckRefFormat })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCheckRefFormat })
	function command.branch() return made({ "--branch" }, {}) end
	--: is_function(command.branch, {  }, { OfGitCheckRefFormat })
	function command.allow_onelevel() return made({ "--allow-onelevel" }, {}) end
	--: is_function(command.allow_onelevel, {  }, { OfGitCheckRefFormat })
	function command.no_allow_onelevel() return made({ "--no-allow-onelevel" }, {}) end
	--: is_function(command.no_allow_onelevel, {  }, { OfGitCheckRefFormat })
	function command.refspec_pattern() return made({ "--refspec-pattern" }, {}) end
	--: is_function(command.refspec_pattern, {  }, { OfGitCheckRefFormat })
	function command.normalize() return made({ "--normalize" }, {}) end
	--: is_function(command.normalize, {  }, { OfGitCheckRefFormat })
	M.check_ref_format = command
end

--: OfGitCheckout = { is = "git checkout", words = List(String), places = List(Place) }
--: extends(OfGitCheckout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git checkout", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCheckout })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "checkout" }, list)
	 end
	--: is_function(command.call, { List(OfGitCheckout) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCheckout })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCheckout })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCheckout })
	function command.detach() return made({ "--detach" }, {}) end
	--: is_function(command.detach, {  }, { OfGitCheckout })
	function command.theirs() return made({ "--theirs" }, {}) end
	--: is_function(command.theirs, {  }, { OfGitCheckout })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitCheckout })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitCheckout })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitCheckout })
	function command.no_progress() return made({ "--no-progress" }, {}) end
	--: is_function(command.no_progress, {  }, { OfGitCheckout })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitCheckout })
	function command.ours() return made({ "--ours" }, {}) end
	--: is_function(command.ours, {  }, { OfGitCheckout })
	function command.theirs_() return made({ "--theirs" }, {}) end
	--: is_function(command.theirs_, {  }, { OfGitCheckout })
	function command.b(value) return made({ "-b", words.text(value) }, {  }) end
	--: is_function(command.b, { String }, { OfGitCheckout })
	function command.B(value) return made({ "-B", words.text(value) }, {  }) end
	--: is_function(command.B, { String }, { OfGitCheckout })
	function command.track(value) if value then return made({ "--track=" .. value }, {  }) end return made({ "--track" }, {}) end
	--: is_function(command.track, { Optional(OneOf("direct", "inherit")) }, { OfGitCheckout })
	function command.no_track() return made({ "--no-track" }, {}) end
	--: is_function(command.no_track, {  }, { OfGitCheckout })
	function command.guess() return made({ "--guess" }, {}) end
	--: is_function(command.guess, {  }, { OfGitCheckout })
	function command.no_guess() return made({ "--no-guess" }, {}) end
	--: is_function(command.no_guess, {  }, { OfGitCheckout })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfGitCheckout })
	function command.detach_() return made({ "--detach" }, {}) end
	--: is_function(command.detach_, {  }, { OfGitCheckout })
	function command.orphan(value) return made({ "--orphan", words.text(value) }, {  }) end
	--: is_function(command.orphan, { String }, { OfGitCheckout })
	function command.ignore_skip_worktree_bits() return made({ "--ignore-skip-worktree-bits" }, {}) end
	--: is_function(command.ignore_skip_worktree_bits, {  }, { OfGitCheckout })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfGitCheckout })
	function command.conflict(value) return made({ "--conflict=" .. words.text(value) }, {  }) end
	--: is_function(command.conflict, { String }, { OfGitCheckout })
	function command.patch_() return made({ "--patch" }, {}) end
	--: is_function(command.patch_, {  }, { OfGitCheckout })
	function command.unified(value) return made({ "--unified=" .. words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfGitCheckout })
	function command.inter_hunk_context(value) return made({ "--inter-hunk-context=" .. words.number(value) }, {  }) end
	--: is_function(command.inter_hunk_context, { Number }, { OfGitCheckout })
	function command.ignore_other_worktrees() return made({ "--ignore-other-worktrees" }, {}) end
	--: is_function(command.ignore_other_worktrees, {  }, { OfGitCheckout })
	function command.overwrite_ignore() return made({ "--overwrite-ignore" }, {}) end
	--: is_function(command.overwrite_ignore, {  }, { OfGitCheckout })
	function command.no_overwrite_ignore() return made({ "--no-overwrite-ignore" }, {}) end
	--: is_function(command.no_overwrite_ignore, {  }, { OfGitCheckout })
	function command.recurse_submodules() return made({ "--recurse-submodules" }, {}) end
	--: is_function(command.recurse_submodules, {  }, { OfGitCheckout })
	function command.no_recurse_submodules() return made({ "--no-recurse-submodules" }, {}) end
	--: is_function(command.no_recurse_submodules, {  }, { OfGitCheckout })
	function command.overlay() return made({ "--overlay" }, {}) end
	--: is_function(command.overlay, {  }, { OfGitCheckout })
	function command.no_overlay() return made({ "--no-overlay" }, {}) end
	--: is_function(command.no_overlay, {  }, { OfGitCheckout })
	function command.pathspec_from_file(value) return made({ "--pathspec-from-file=" .. value.path }, { value }) end
	--: is_function(command.pathspec_from_file, { Place }, { OfGitCheckout })
	function command.pathspec_file_nul() return made({ "--pathspec-file-nul" }, {}) end
	--: is_function(command.pathspec_file_nul, {  }, { OfGitCheckout })
	M.checkout = command
end

--: OfGitCheckoutCheckout = { is = "git checkout checkout", words = List(String), places = List(Place) }
--: extends(OfGitCheckoutCheckout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git checkout checkout", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCheckoutCheckout })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "checkout", "checkout" }, list)
	 end
	--: is_function(command.call, { List(OfGitCheckoutCheckout) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCheckoutCheckout })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCheckoutCheckout })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCheckoutCheckout })
	function command.b(value) return made({ "-b", words.text(value) }, {  }) end
	--: is_function(command.b, { String }, { OfGitCheckoutCheckout })
	function command.B(value) return made({ "-B", words.text(value) }, {  }) end
	--: is_function(command.B, { String }, { OfGitCheckoutCheckout })
	function command.detach() return made({ "--detach" }, {}) end
	--: is_function(command.detach, {  }, { OfGitCheckoutCheckout })
	function command.pathspec_from_file(value) return made({ "--pathspec-from-file=" .. value.path }, { value }) end
	--: is_function(command.pathspec_from_file, { Place }, { OfGitCheckoutCheckout })
	function command.pathspec_file_nul() return made({ "--pathspec-file-nul" }, {}) end
	--: is_function(command.pathspec_file_nul, {  }, { OfGitCheckoutCheckout })
	function command.f() return made({ "-f" }, {}) end
	--: is_function(command.f, {  }, { OfGitCheckoutCheckout })
	function command.ours() return made({ "--ours" }, {}) end
	--: is_function(command.ours, {  }, { OfGitCheckoutCheckout })
	function command.theirs() return made({ "--theirs" }, {}) end
	--: is_function(command.theirs, {  }, { OfGitCheckoutCheckout })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfGitCheckoutCheckout })
	function command.conflict(value) return made({ "--conflict=" .. words.text(value) }, {  }) end
	--: is_function(command.conflict, { String }, { OfGitCheckoutCheckout })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfGitCheckoutCheckout })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitCheckoutCheckout })
	M.checkout_checkout = command
end

--: OfGitCheckoutIndex = { is = "git checkout-index", words = List(String), places = List(Place) }
--: extends(OfGitCheckoutIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git checkout-index", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCheckoutIndex })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "checkout-index" }, list)
	 end
	--: is_function(command.call, { List(OfGitCheckoutIndex) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCheckoutIndex })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCheckoutIndex })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCheckoutIndex })
	function command.index() return made({ "--index" }, {}) end
	--: is_function(command.index, {  }, { OfGitCheckoutIndex })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitCheckoutIndex })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitCheckoutIndex })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitCheckoutIndex })
	function command.no_create() return made({ "--no-create" }, {}) end
	--: is_function(command.no_create, {  }, { OfGitCheckoutIndex })
	function command.prefix(value) return made({ "--prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.prefix, { String }, { OfGitCheckoutIndex })
	function command.stage(value) return made({ "--stage=" .. words.text(value) }, {  }) end
	--: is_function(command.stage, { String }, { OfGitCheckoutIndex })
	function command.temp() return made({ "--temp" }, {}) end
	--: is_function(command.temp, {  }, { OfGitCheckoutIndex })
	function command.ignore_skip_worktree_bits() return made({ "--ignore-skip-worktree-bits" }, {}) end
	--: is_function(command.ignore_skip_worktree_bits, {  }, { OfGitCheckoutIndex })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitCheckoutIndex })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitCheckoutIndex })
	M.checkout_index = command
end

--: OfGitCherry = { is = "git cherry", words = List(String), places = List(Place) }
--: extends(OfGitCherry, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git cherry", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCherry })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "cherry" }, list)
	 end
	--: is_function(command.call, { List(OfGitCherry) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCherry })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCherry })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCherry })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfGitCherry })
	M.cherry = command
end

--: OfGitCherryPick = { is = "git cherry-pick", words = List(String), places = List(Place) }
--: extends(OfGitCherryPick, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git cherry-pick", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCherryPick })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "cherry-pick" }, list)
	 end
	--: is_function(command.call, { List(OfGitCherryPick) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCherryPick })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCherryPick })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCherryPick })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfGitCherryPick })
	function command.edit_() return made({ "--edit" }, {}) end
	--: is_function(command.edit_, {  }, { OfGitCherryPick })
	function command.cleanup(value) return made({ "--cleanup=" .. words.text(value) }, {  }) end
	--: is_function(command.cleanup, { String }, { OfGitCherryPick })
	function command.x() return made({ "-x" }, {}) end
	--: is_function(command.x, {  }, { OfGitCherryPick })
	function command.r() return made({ "-r" }, {}) end
	--: is_function(command.r, {  }, { OfGitCherryPick })
	function command.mainline(value) return made({ "--mainline", words.number(value) }, {  }) end
	--: is_function(command.mainline, { Number }, { OfGitCherryPick })
	function command.no_commit() return made({ "--no-commit" }, {}) end
	--: is_function(command.no_commit, {  }, { OfGitCherryPick })
	function command.signoff() return made({ "--signoff" }, {}) end
	--: is_function(command.signoff, {  }, { OfGitCherryPick })
	function command.gpg_sign(value) if value then return made({ "--gpg-sign=" .. words.text(value) }, {  }) end return made({ "--gpg-sign" }, {}) end
	--: is_function(command.gpg_sign, { Optional(String) }, { OfGitCherryPick })
	function command.no_gpg_sign() return made({ "--no-gpg-sign" }, {}) end
	--: is_function(command.no_gpg_sign, {  }, { OfGitCherryPick })
	function command.ff() return made({ "--ff" }, {}) end
	--: is_function(command.ff, {  }, { OfGitCherryPick })
	function command.allow_empty() return made({ "--allow-empty" }, {}) end
	--: is_function(command.allow_empty, {  }, { OfGitCherryPick })
	function command.allow_empty_message() return made({ "--allow-empty-message" }, {}) end
	--: is_function(command.allow_empty_message, {  }, { OfGitCherryPick })
	function command.empty(value) return made({ "--empty=" .. value }, {  }) end
	--: is_function(command.empty, { OneOf("drop", "keep", "stop") }, { OfGitCherryPick })
	function command.keep_redundant_commits() return made({ "--keep-redundant-commits" }, {}) end
	--: is_function(command.keep_redundant_commits, {  }, { OfGitCherryPick })
	function command.strategy(value) return made({ "--strategy=" .. words.text(value) }, {  }) end
	--: is_function(command.strategy, { String }, { OfGitCherryPick })
	function command.strategy_option(value) return made({ "--strategy-option=" .. words.text(value) }, {  }) end
	--: is_function(command.strategy_option, { String }, { OfGitCherryPick })
	function command.rerere_autoupdate() return made({ "--rerere-autoupdate" }, {}) end
	--: is_function(command.rerere_autoupdate, {  }, { OfGitCherryPick })
	function command.no_rerere_autoupdate() return made({ "--no-rerere-autoupdate" }, {}) end
	--: is_function(command.no_rerere_autoupdate, {  }, { OfGitCherryPick })
	function command.continue() return made({ "--continue" }, {}) end
	--: is_function(command.continue, {  }, { OfGitCherryPick })
	function command.skip() return made({ "--skip" }, {}) end
	--: is_function(command.skip, {  }, { OfGitCherryPick })
	function command.quit() return made({ "--quit" }, {}) end
	--: is_function(command.quit, {  }, { OfGitCherryPick })
	function command.abort() return made({ "--abort" }, {}) end
	--: is_function(command.abort, {  }, { OfGitCherryPick })
	M.cherry_pick = command
end

--: OfGitCitool = { is = "git citool", words = List(String), places = List(Place) }
--: extends(OfGitCitool, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git citool", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCitool })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "citool" }, list)
	 end
	--: is_function(command.call, { List(OfGitCitool) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCitool })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCitool })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCitool })
	M.citool = command
end

--: OfGitClean = { is = "git clean", words = List(String), places = List(Place) }
--: extends(OfGitClean, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git clean", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitClean })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "clean" }, list)
	 end
	--: is_function(command.call, { List(OfGitClean) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitClean })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitClean })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitClean })
	function command.d() return made({ "-d" }, {}) end
	--: is_function(command.d, {  }, { OfGitClean })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitClean })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfGitClean })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitClean })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitClean })
	function command.exclude(value) return made({ "--exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfGitClean })
	function command.x() return made({ "-x" }, {}) end
	--: is_function(command.x, {  }, { OfGitClean })
	function command.X() return made({ "-X" }, {}) end
	--: is_function(command.X, {  }, { OfGitClean })
	M.clean = command
end

--: OfGitClone = { is = "git clone", words = List(String), places = List(Place) }
--: extends(OfGitClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git clone", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitClone })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "clone" }, list)
	 end
	--: is_function(command.call, { List(OfGitClone) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitClone })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitClone })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitClone })
	function command.local_() return made({ "--local" }, {}) end
	--: is_function(command.local_, {  }, { OfGitClone })
	function command.no_hardlinks() return made({ "--no-hardlinks" }, {}) end
	--: is_function(command.no_hardlinks, {  }, { OfGitClone })
	function command.shared() return made({ "--shared" }, {}) end
	--: is_function(command.shared, {  }, { OfGitClone })
	function command.reference(value) return made({ "--reference=" .. words.text(value) }, {  }) end
	--: is_function(command.reference, { String }, { OfGitClone })
	function command.reference_if_able(value) return made({ "--reference-if-able=" .. words.text(value) }, {  }) end
	--: is_function(command.reference_if_able, { String }, { OfGitClone })
	function command.dissociate() return made({ "--dissociate" }, {}) end
	--: is_function(command.dissociate, {  }, { OfGitClone })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitClone })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitClone })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitClone })
	function command.server_option(value) return made({ "--server-option=" .. words.text(value) }, {  }) end
	--: is_function(command.server_option, { String }, { OfGitClone })
	function command.no_checkout() return made({ "--no-checkout" }, {}) end
	--: is_function(command.no_checkout, {  }, { OfGitClone })
	function command.no_reject_shallow() return made({ "--no-reject-shallow" }, {}) end
	--: is_function(command.no_reject_shallow, {  }, { OfGitClone })
	function command.reject_shallow() return made({ "--reject-shallow" }, {}) end
	--: is_function(command.reject_shallow, {  }, { OfGitClone })
	function command.bare() return made({ "--bare" }, {}) end
	--: is_function(command.bare, {  }, { OfGitClone })
	function command.sparse() return made({ "--sparse" }, {}) end
	--: is_function(command.sparse, {  }, { OfGitClone })
	function command.filter(value) return made({ "--filter=" .. words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfGitClone })
	function command.also_filter_submodules() return made({ "--also-filter-submodules" }, {}) end
	--: is_function(command.also_filter_submodules, {  }, { OfGitClone })
	function command.mirror() return made({ "--mirror" }, {}) end
	--: is_function(command.mirror, {  }, { OfGitClone })
	function command.origin(value) return made({ "--origin=" .. words.text(value) }, {  }) end
	--: is_function(command.origin, { String }, { OfGitClone })
	function command.branch(value) return made({ "--branch=" .. words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfGitClone })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfGitClone })
	function command.upload_pack(value) return made({ "--upload-pack=" .. words.text(value) }, {  }) end
	--: is_function(command.upload_pack, { String }, { OfGitClone })
	function command.template(value) return made({ "--template=" .. value.path }, { value }) end
	--: is_function(command.template, { Place }, { OfGitClone })
	function command.config(value) return made({ "--config=" .. words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfGitClone })
	function command.depth(value) return made({ "--depth=" .. words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGitClone })
	function command.shallow_since(value) return made({ "--shallow-since=" .. words.text(value) }, {  }) end
	--: is_function(command.shallow_since, { String }, { OfGitClone })
	function command.shallow_exclude(value) return made({ "--shallow-exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.shallow_exclude, { String }, { OfGitClone })
	function command.single_branch() return made({ "--single-branch" }, {}) end
	--: is_function(command.single_branch, {  }, { OfGitClone })
	function command.no_single_branch() return made({ "--no-single-branch" }, {}) end
	--: is_function(command.no_single_branch, {  }, { OfGitClone })
	function command.tags() return made({ "--tags" }, {}) end
	--: is_function(command.tags, {  }, { OfGitClone })
	function command.no_tags() return made({ "--no-tags" }, {}) end
	--: is_function(command.no_tags, {  }, { OfGitClone })
	function command.recurse_submodules(value) if value then return made({ "--recurse-submodules=" .. words.text(value) }, {  }) end return made({ "--recurse-submodules" }, {}) end
	--: is_function(command.recurse_submodules, { Optional(String) }, { OfGitClone })
	function command.shallow_submodules() return made({ "--shallow-submodules" }, {}) end
	--: is_function(command.shallow_submodules, {  }, { OfGitClone })
	function command.no_shallow_submodules() return made({ "--no-shallow-submodules" }, {}) end
	--: is_function(command.no_shallow_submodules, {  }, { OfGitClone })
	function command.remote_submodules() return made({ "--remote-submodules" }, {}) end
	--: is_function(command.remote_submodules, {  }, { OfGitClone })
	function command.no_remote_submodules() return made({ "--no-remote-submodules" }, {}) end
	--: is_function(command.no_remote_submodules, {  }, { OfGitClone })
	function command.separate_git_dir(value) return made({ "--separate-git-dir=" .. value.path }, { value }) end
	--: is_function(command.separate_git_dir, { Place }, { OfGitClone })
	function command.ref_format(value) return made({ "--ref-format=" .. words.text(value) }, {  }) end
	--: is_function(command.ref_format, { String }, { OfGitClone })
	function command.jobs(value) return made({ "--jobs=" .. words.number(value) }, {  }) end
	--: is_function(command.jobs, { Number }, { OfGitClone })
	function command.bundle_uri(value) return made({ "--bundle-uri=" .. words.text(value) }, {  }) end
	--: is_function(command.bundle_uri, { String }, { OfGitClone })
	M.clone = command
end

--: OfGitColumn = { is = "git column", words = List(String), places = List(Place) }
--: extends(OfGitColumn, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git column", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitColumn })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "column" }, list)
	 end
	--: is_function(command.call, { List(OfGitColumn) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitColumn })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitColumn })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitColumn })
	function command.command(value) return made({ "--command=" .. words.text(value) }, {  }) end
	--: is_function(command.command, { String }, { OfGitColumn })
	function command.mode(value) return made({ "--mode=" .. words.text(value) }, {  }) end
	--: is_function(command.mode, { String }, { OfGitColumn })
	function command.raw_mode(value) return made({ "--raw-mode=" .. words.number(value) }, {  }) end
	--: is_function(command.raw_mode, { Number }, { OfGitColumn })
	function command.width(value) return made({ "--width=" .. words.text(value) }, {  }) end
	--: is_function(command.width, { String }, { OfGitColumn })
	function command.indent(value) return made({ "--indent=" .. words.text(value) }, {  }) end
	--: is_function(command.indent, { String }, { OfGitColumn })
	function command.nl(value) return made({ "--nl=" .. words.text(value) }, {  }) end
	--: is_function(command.nl, { String }, { OfGitColumn })
	function command.padding(value) return made({ "--padding=" .. words.number(value) }, {  }) end
	--: is_function(command.padding, { Number }, { OfGitColumn })
	M.column = command
end

--: OfGitCommit = { is = "git commit", words = List(String), places = List(Place) }
--: extends(OfGitCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git commit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCommit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "commit" }, list)
	 end
	--: is_function(command.call, { List(OfGitCommit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCommit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCommit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCommit })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfGitCommit })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitCommit })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitCommit })
	function command.patch_() return made({ "--patch" }, {}) end
	--: is_function(command.patch_, {  }, { OfGitCommit })
	function command.unified(value) return made({ "--unified=" .. words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfGitCommit })
	function command.inter_hunk_context(value) return made({ "--inter-hunk-context=" .. words.number(value) }, {  }) end
	--: is_function(command.inter_hunk_context, { Number }, { OfGitCommit })
	function command.reuse_message(value) return made({ "--reuse-message=" .. words.text(value) }, {  }) end
	--: is_function(command.reuse_message, { String }, { OfGitCommit })
	function command.reedit_message(value) return made({ "--reedit-message=" .. words.text(value) }, {  }) end
	--: is_function(command.reedit_message, { String }, { OfGitCommit })
	function command.fixup(value) return made({ "--fixup=" .. words.text(value) }, {  }) end
	--: is_function(command.fixup, { String }, { OfGitCommit })
	function command.squash(value) return made({ "--squash=" .. words.text(value) }, {  }) end
	--: is_function(command.squash, { String }, { OfGitCommit })
	function command.reset_author() return made({ "--reset-author" }, {}) end
	--: is_function(command.reset_author, {  }, { OfGitCommit })
	function command.short() return made({ "--short" }, {}) end
	--: is_function(command.short, {  }, { OfGitCommit })
	function command.branch() return made({ "--branch" }, {}) end
	--: is_function(command.branch, {  }, { OfGitCommit })
	function command.porcelain() return made({ "--porcelain" }, {}) end
	--: is_function(command.porcelain, {  }, { OfGitCommit })
	function command.long() return made({ "--long" }, {}) end
	--: is_function(command.long, {  }, { OfGitCommit })
	function command.null() return made({ "--null" }, {}) end
	--: is_function(command.null, {  }, { OfGitCommit })
	function command.file(value) return made({ "--file=" .. value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfGitCommit })
	function command.author(value) return made({ "--author=" .. words.text(value) }, {  }) end
	--: is_function(command.author, { String }, { OfGitCommit })
	function command.date(value) return made({ "--date=" .. words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfGitCommit })
	function command.message(value) return made({ "--message=" .. words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfGitCommit })
	function command.template(value) return made({ "--template=" .. value.path }, { value }) end
	--: is_function(command.template, { Place }, { OfGitCommit })
	function command.signoff() return made({ "--signoff" }, {}) end
	--: is_function(command.signoff, {  }, { OfGitCommit })
	function command.no_signoff() return made({ "--no-signoff" }, {}) end
	--: is_function(command.no_signoff, {  }, { OfGitCommit })
	function command.trailer(value) return made({ "--trailer", words.text(value) }, {  }) end
	--: is_function(command.trailer, { String }, { OfGitCommit })
	function command.verify() return made({ "--verify" }, {}) end
	--: is_function(command.verify, {  }, { OfGitCommit })
	function command.no_verify() return made({ "--no-verify" }, {}) end
	--: is_function(command.no_verify, {  }, { OfGitCommit })
	function command.allow_empty() return made({ "--allow-empty" }, {}) end
	--: is_function(command.allow_empty, {  }, { OfGitCommit })
	function command.allow_empty_message() return made({ "--allow-empty-message" }, {}) end
	--: is_function(command.allow_empty_message, {  }, { OfGitCommit })
	function command.cleanup(value) return made({ "--cleanup=" .. words.text(value) }, {  }) end
	--: is_function(command.cleanup, { String }, { OfGitCommit })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfGitCommit })
	function command.no_edit() return made({ "--no-edit" }, {}) end
	--: is_function(command.no_edit, {  }, { OfGitCommit })
	function command.amend() return made({ "--amend" }, {}) end
	--: is_function(command.amend, {  }, { OfGitCommit })
	function command.no_post_rewrite() return made({ "--no-post-rewrite" }, {}) end
	--: is_function(command.no_post_rewrite, {  }, { OfGitCommit })
	function command.include() return made({ "--include" }, {}) end
	--: is_function(command.include, {  }, { OfGitCommit })
	function command.only() return made({ "--only" }, {}) end
	--: is_function(command.only, {  }, { OfGitCommit })
	function command.pathspec_from_file(value) return made({ "--pathspec-from-file=" .. value.path }, { value }) end
	--: is_function(command.pathspec_from_file, { Place }, { OfGitCommit })
	function command.pathspec_file_nul() return made({ "--pathspec-file-nul" }, {}) end
	--: is_function(command.pathspec_file_nul, {  }, { OfGitCommit })
	function command.untracked_files(value) if value then return made({ "--untracked-files=" .. words.text(value) }, {  }) end return made({ "--untracked-files" }, {}) end
	--: is_function(command.untracked_files, { Optional(String) }, { OfGitCommit })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitCommit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitCommit })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitCommit })
	function command.status() return made({ "--status" }, {}) end
	--: is_function(command.status, {  }, { OfGitCommit })
	function command.no_status() return made({ "--no-status" }, {}) end
	--: is_function(command.no_status, {  }, { OfGitCommit })
	function command.gpg_sign(value) if value then return made({ "--gpg-sign=" .. words.text(value) }, {  }) end return made({ "--gpg-sign" }, {}) end
	--: is_function(command.gpg_sign, { Optional(String) }, { OfGitCommit })
	function command.no_gpg_sign() return made({ "--no-gpg-sign" }, {}) end
	--: is_function(command.no_gpg_sign, {  }, { OfGitCommit })
	M.commit = command
end

--: OfGitCommitGraph = { is = "git commit-graph", words = List(String), places = List(Place) }
--: extends(OfGitCommitGraph, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git commit-graph", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCommitGraph })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "commit-graph" }, list)
	 end
	--: is_function(command.call, { List(OfGitCommitGraph) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCommitGraph })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCommitGraph })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCommitGraph })
	function command.shallow() return made({ "--shallow" }, {}) end
	--: is_function(command.shallow, {  }, { OfGitCommitGraph })
	function command.append() return made({ "--append" }, {}) end
	--: is_function(command.append, {  }, { OfGitCommitGraph })
	function command.object_dir(value) return made({ "--object-dir", value.path }, { value }) end
	--: is_function(command.object_dir, { Place }, { OfGitCommitGraph })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitCommitGraph })
	function command.no_progress() return made({ "--no-progress" }, {}) end
	--: is_function(command.no_progress, {  }, { OfGitCommitGraph })
	M.commit_graph = command
end

--: OfGitCommitGraphVerify = { is = "git commit-graph verify", words = List(String), places = List(Place) }
--: extends(OfGitCommitGraphVerify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git commit-graph verify", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCommitGraphVerify })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "commit-graph", "verify" }, list)
	 end
	--: is_function(command.call, { List(OfGitCommitGraphVerify) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCommitGraphVerify })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCommitGraphVerify })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCommitGraphVerify })
	M.commit_graph_verify = command
end

--: OfGitCommitGraphWrite = { is = "git commit-graph write", words = List(String), places = List(Place) }
--: extends(OfGitCommitGraphWrite, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git commit-graph write", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCommitGraphWrite })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "commit-graph", "write" }, list)
	 end
	--: is_function(command.call, { List(OfGitCommitGraphWrite) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCommitGraphWrite })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCommitGraphWrite })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCommitGraphWrite })
	M.commit_graph_write = command
end

--: OfGitCommitTree = { is = "git commit-tree", words = List(String), places = List(Place) }
--: extends(OfGitCommitTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git commit-tree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCommitTree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "commit-tree" }, list)
	 end
	--: is_function(command.call, { List(OfGitCommitTree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCommitTree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCommitTree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCommitTree })
	function command.p(value) return made({ "-p", words.text(value) }, {  }) end
	--: is_function(command.p, { String }, { OfGitCommitTree })
	function command.m(value) return made({ "-m", words.text(value) }, {  }) end
	--: is_function(command.m, { String }, { OfGitCommitTree })
	function command.F(value) return made({ "-F", value.path }, { value }) end
	--: is_function(command.F, { Place }, { OfGitCommitTree })
	function command.gpg_sign(value) if value then return made({ "--gpg-sign=" .. words.text(value) }, {  }) end return made({ "--gpg-sign" }, {}) end
	--: is_function(command.gpg_sign, { Optional(String) }, { OfGitCommitTree })
	function command.no_gpg_sign() return made({ "--no-gpg-sign" }, {}) end
	--: is_function(command.no_gpg_sign, {  }, { OfGitCommitTree })
	M.commit_tree = command
end

--: OfGitConfig = { is = "git config", words = List(String), places = List(Place) }
--: extends(OfGitConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git config", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitConfig })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "config" }, list)
	 end
	--: is_function(command.call, { List(OfGitConfig) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitConfig })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitConfig })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitConfig })
	function command.replace_all() return made({ "--replace-all" }, {}) end
	--: is_function(command.replace_all, {  }, { OfGitConfig })
	function command.append() return made({ "--append" }, {}) end
	--: is_function(command.append, {  }, { OfGitConfig })
	function command.comment(value) return made({ "--comment", words.text(value) }, {  }) end
	--: is_function(command.comment, { String }, { OfGitConfig })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitConfig })
	function command.regexp() return made({ "--regexp" }, {}) end
	--: is_function(command.regexp, {  }, { OfGitConfig })
	function command.url(value) return made({ "--url=" .. words.text(value) }, {  }) end
	--: is_function(command.url, { String }, { OfGitConfig })
	function command.global() return made({ "--global" }, {}) end
	--: is_function(command.global, {  }, { OfGitConfig })
	function command.system() return made({ "--system" }, {}) end
	--: is_function(command.system, {  }, { OfGitConfig })
	function command.local_() return made({ "--local" }, {}) end
	--: is_function(command.local_, {  }, { OfGitConfig })
	function command.worktree() return made({ "--worktree" }, {}) end
	--: is_function(command.worktree, {  }, { OfGitConfig })
	function command.file(value) return made({ "--file", value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfGitConfig })
	function command.blob(value) return made({ "--blob", words.text(value) }, {  }) end
	--: is_function(command.blob, { String }, { OfGitConfig })
	function command.value(value) return made({ "--value=" .. words.text(value) }, {  }) end
	--: is_function(command.value, { String }, { OfGitConfig })
	function command.no_value() return made({ "--no-value" }, {}) end
	--: is_function(command.no_value, {  }, { OfGitConfig })
	function command.fixed_value() return made({ "--fixed-value" }, {}) end
	--: is_function(command.fixed_value, {  }, { OfGitConfig })
	function command.type(value) return made({ "--type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfGitConfig })
	function command.bool() return made({ "--bool" }, {}) end
	--: is_function(command.bool, {  }, { OfGitConfig })
	function command.int() return made({ "--int" }, {}) end
	--: is_function(command.int, {  }, { OfGitConfig })
	function command.bool_or_int() return made({ "--bool-or-int" }, {}) end
	--: is_function(command.bool_or_int, {  }, { OfGitConfig })
	function command.path_() return made({ "--path" }, {}) end
	--: is_function(command.path_, {  }, { OfGitConfig })
	function command.expiry_date() return made({ "--expiry-date" }, {}) end
	--: is_function(command.expiry_date, {  }, { OfGitConfig })
	function command.no_type() return made({ "--no-type" }, {}) end
	--: is_function(command.no_type, {  }, { OfGitConfig })
	function command.null() return made({ "--null" }, {}) end
	--: is_function(command.null, {  }, { OfGitConfig })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfGitConfig })
	function command.show_names() return made({ "--show-names" }, {}) end
	--: is_function(command.show_names, {  }, { OfGitConfig })
	function command.no_show_names() return made({ "--no-show-names" }, {}) end
	--: is_function(command.no_show_names, {  }, { OfGitConfig })
	function command.show_origin() return made({ "--show-origin" }, {}) end
	--: is_function(command.show_origin, {  }, { OfGitConfig })
	function command.show_scope() return made({ "--show-scope" }, {}) end
	--: is_function(command.show_scope, {  }, { OfGitConfig })
	function command.get_colorbool(values) local list = { "--get-colorbool" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.get_colorbool, { List(String) }, { OfGitConfig })
	function command.includes() return made({ "--includes" }, {}) end
	--: is_function(command.includes, {  }, { OfGitConfig })
	function command.no_includes() return made({ "--no-includes" }, {}) end
	--: is_function(command.no_includes, {  }, { OfGitConfig })
	function command.default(value) return made({ "--default", words.text(value) }, {  }) end
	--: is_function(command.default, { String }, { OfGitConfig })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfGitConfig })
	function command.get(values) local list = { "--get" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.get, { List(String) }, { OfGitConfig })
	function command.get_all(values) local list = { "--get-all" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.get_all, { List(String) }, { OfGitConfig })
	function command.get_regexp(value) return made({ "--get-regexp", words.text(value) }, {  }) end
	--: is_function(command.get_regexp, { String }, { OfGitConfig })
	function command.get_urlmatch(value, value_2) return made({ "--get-urlmatch", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.get_urlmatch, { String, String }, { OfGitConfig })
	function command.get_color(values) local list = { "--get-color" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.get_color, { List(String) }, { OfGitConfig })
	function command.add(value, value_2) return made({ "--add", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.add, { String, String }, { OfGitConfig })
	function command.unset(values) local list = { "--unset" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.unset, { List(String) }, { OfGitConfig })
	function command.unset_all(values) local list = { "--unset-all" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.unset_all, { List(String) }, { OfGitConfig })
	function command.rename_section(value, value_2) return made({ "--rename-section", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.rename_section, { String, String }, { OfGitConfig })
	function command.remove_section(value) return made({ "--remove-section", words.text(value) }, {  }) end
	--: is_function(command.remove_section, { String }, { OfGitConfig })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfGitConfig })
	M.config = command
end

--: OfGitConfigConfig = { is = "git config config", words = List(String), places = List(Place) }
--: extends(OfGitConfigConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git config config", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitConfigConfig })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "config", "config" }, list)
	 end
	--: is_function(command.call, { List(OfGitConfigConfig) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitConfigConfig })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitConfigConfig })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitConfigConfig })
	M.config_config = command
end

--: OfGitCountObjects = { is = "git count-objects", words = List(String), places = List(Place) }
--: extends(OfGitCountObjects, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git count-objects", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCountObjects })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "count-objects" }, list)
	 end
	--: is_function(command.call, { List(OfGitCountObjects) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCountObjects })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCountObjects })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCountObjects })
	function command.human_readable() return made({ "--human-readable" }, {}) end
	--: is_function(command.human_readable, {  }, { OfGitCountObjects })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitCountObjects })
	function command.human_readable_() return made({ "--human-readable" }, {}) end
	--: is_function(command.human_readable_, {  }, { OfGitCountObjects })
	M.count_objects = command
end

--: OfGitCvsexportcommit = { is = "git cvsexportcommit", words = List(String), places = List(Place) }
--: extends(OfGitCvsexportcommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git cvsexportcommit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCvsexportcommit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "cvsexportcommit" }, list)
	 end
	--: is_function(command.call, { List(OfGitCvsexportcommit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCvsexportcommit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCvsexportcommit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCvsexportcommit })
	function command.h() return made({ "-h" }, {}) end
	--: is_function(command.h, {  }, { OfGitCvsexportcommit })
	function command.c() return made({ "-c" }, {}) end
	--: is_function(command.c, {  }, { OfGitCvsexportcommit })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfGitCvsexportcommit })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGitCvsexportcommit })
	function command.d(value) return made({ "-d", words.text(value) }, {  }) end
	--: is_function(command.d, { String }, { OfGitCvsexportcommit })
	function command.f() return made({ "-f" }, {}) end
	--: is_function(command.f, {  }, { OfGitCvsexportcommit })
	function command.P() return made({ "-P" }, {}) end
	--: is_function(command.P, {  }, { OfGitCvsexportcommit })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfGitCvsexportcommit })
	function command.u() return made({ "-u" }, {}) end
	--: is_function(command.u, {  }, { OfGitCvsexportcommit })
	function command.k() return made({ "-k" }, {}) end
	--: is_function(command.k, {  }, { OfGitCvsexportcommit })
	function command.w() return made({ "-w" }, {}) end
	--: is_function(command.w, {  }, { OfGitCvsexportcommit })
	function command.W() return made({ "-W" }, {}) end
	--: is_function(command.W, {  }, { OfGitCvsexportcommit })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfGitCvsexportcommit })
	M.cvsexportcommit = command
end

--: OfGitCvsimport = { is = "git cvsimport", words = List(String), places = List(Place) }
--: extends(OfGitCvsimport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git cvsimport", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitCvsimport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "cvsimport" }, list)
	 end
	--: is_function(command.call, { List(OfGitCvsimport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitCvsimport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitCvsimport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitCvsimport })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfGitCvsimport })
	function command.d(value) return made({ "-d", words.text(value) }, {  }) end
	--: is_function(command.d, { String }, { OfGitCvsimport })
	function command.C(value) return made({ "-C", value.path }, { value }) end
	--: is_function(command.C, { Place }, { OfGitCvsimport })
	function command.r(value) return made({ "-r", words.text(value) }, {  }) end
	--: is_function(command.r, { String }, { OfGitCvsimport })
	function command.o(value) return made({ "-o", words.text(value) }, {  }) end
	--: is_function(command.o, { String }, { OfGitCvsimport })
	function command.i() return made({ "-i" }, {}) end
	--: is_function(command.i, {  }, { OfGitCvsimport })
	function command.k() return made({ "-k" }, {}) end
	--: is_function(command.k, {  }, { OfGitCvsimport })
	function command.u() return made({ "-u" }, {}) end
	--: is_function(command.u, {  }, { OfGitCvsimport })
	function command.s(value) return made({ "-s", words.text(value) }, {  }) end
	--: is_function(command.s, { String }, { OfGitCvsimport })
	function command.p(value) return made({ "-p", words.text(value) }, {  }) end
	--: is_function(command.p, { String }, { OfGitCvsimport })
	function command.z(value) return made({ "-z", words.text(value) }, {  }) end
	--: is_function(command.z, { String }, { OfGitCvsimport })
	function command.P(value) return made({ "-P", value.path }, { value }) end
	--: is_function(command.P, { Place }, { OfGitCvsimport })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfGitCvsimport })
	function command.M(value) return made({ "-M", words.text(value) }, {  }) end
	--: is_function(command.M, { String }, { OfGitCvsimport })
	function command.S(value) return made({ "-S", words.text(value) }, {  }) end
	--: is_function(command.S, { String }, { OfGitCvsimport })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGitCvsimport })
	function command.L(value) return made({ "-L", words.text(value) }, {  }) end
	--: is_function(command.L, { String }, { OfGitCvsimport })
	function command.A(value) return made({ "-A", value.path }, { value }) end
	--: is_function(command.A, { Place }, { OfGitCvsimport })
	function command.R() return made({ "-R" }, {}) end
	--: is_function(command.R, {  }, { OfGitCvsimport })
	function command.h() return made({ "-h" }, {}) end
	--: is_function(command.h, {  }, { OfGitCvsimport })
	M.cvsimport = command
end

--: OfGitDaemon = { is = "git daemon", words = List(String), places = List(Place) }
--: extends(OfGitDaemon, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git daemon", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitDaemon })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "daemon" }, list)
	 end
	--: is_function(command.call, { List(OfGitDaemon) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitDaemon })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitDaemon })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitDaemon })
	function command.strict_paths() return made({ "--strict-paths" }, {}) end
	--: is_function(command.strict_paths, {  }, { OfGitDaemon })
	function command.base_path(value) return made({ "--base-path=" .. value.path }, { value }) end
	--: is_function(command.base_path, { Place }, { OfGitDaemon })
	function command.base_path_relaxed() return made({ "--base-path-relaxed" }, {}) end
	--: is_function(command.base_path_relaxed, {  }, { OfGitDaemon })
	function command.interpolated_path(value) return made({ "--interpolated-path=" .. words.text(value) }, {  }) end
	--: is_function(command.interpolated_path, { String }, { OfGitDaemon })
	function command.export_all() return made({ "--export-all" }, {}) end
	--: is_function(command.export_all, {  }, { OfGitDaemon })
	function command.inetd() return made({ "--inetd" }, {}) end
	--: is_function(command.inetd, {  }, { OfGitDaemon })
	function command.listen(value) return made({ "--listen=" .. words.text(value) }, {  }) end
	--: is_function(command.listen, { String }, { OfGitDaemon })
	function command.port(value) return made({ "--port=" .. words.number(value) }, {  }) end
	--: is_function(command.port, { Number }, { OfGitDaemon })
	function command.init_timeout(value) return made({ "--init-timeout=" .. words.number(value) }, {  }) end
	--: is_function(command.init_timeout, { Number }, { OfGitDaemon })
	function command.timeout(value) return made({ "--timeout=" .. words.number(value) }, {  }) end
	--: is_function(command.timeout, { Number }, { OfGitDaemon })
	function command.max_connections(value) return made({ "--max-connections=" .. words.number(value) }, {  }) end
	--: is_function(command.max_connections, { Number }, { OfGitDaemon })
	function command.syslog() return made({ "--syslog" }, {}) end
	--: is_function(command.syslog, {  }, { OfGitDaemon })
	function command.log_destination(value) return made({ "--log-destination=" .. words.text(value) }, {  }) end
	--: is_function(command.log_destination, { String }, { OfGitDaemon })
	function command.user_path() return made({ "--user-path" }, {}) end
	--: is_function(command.user_path, {  }, { OfGitDaemon })
	function command.user_path_(value) return made({ "--user-path=" .. value.path }, { value }) end
	--: is_function(command.user_path_, { Place }, { OfGitDaemon })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitDaemon })
	function command.reuseaddr() return made({ "--reuseaddr" }, {}) end
	--: is_function(command.reuseaddr, {  }, { OfGitDaemon })
	function command.detach() return made({ "--detach" }, {}) end
	--: is_function(command.detach, {  }, { OfGitDaemon })
	function command.pid_file(value) return made({ "--pid-file=" .. value.path }, { value }) end
	--: is_function(command.pid_file, { Place }, { OfGitDaemon })
	function command.user(value) return made({ "--user=" .. words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfGitDaemon })
	function command.group(value) return made({ "--group=" .. words.text(value) }, {  }) end
	--: is_function(command.group, { String }, { OfGitDaemon })
	function command.enable(value) return made({ "--enable=" .. words.text(value) }, {  }) end
	--: is_function(command.enable, { String }, { OfGitDaemon })
	function command.disable(value) return made({ "--disable=" .. words.text(value) }, {  }) end
	--: is_function(command.disable, { String }, { OfGitDaemon })
	function command.allow_override(value) return made({ "--allow-override=" .. words.text(value) }, {  }) end
	--: is_function(command.allow_override, { String }, { OfGitDaemon })
	function command.forbid_override(value) return made({ "--forbid-override=" .. words.text(value) }, {  }) end
	--: is_function(command.forbid_override, { String }, { OfGitDaemon })
	function command.informative_errors() return made({ "--informative-errors" }, {}) end
	--: is_function(command.informative_errors, {  }, { OfGitDaemon })
	function command.no_informative_errors() return made({ "--no-informative-errors" }, {}) end
	--: is_function(command.no_informative_errors, {  }, { OfGitDaemon })
	function command.access_hook(value) return made({ "--access-hook=" .. value.path }, { value }) end
	--: is_function(command.access_hook, { Place }, { OfGitDaemon })
	M.daemon = command
end

--: OfGitDescribe = { is = "git describe", words = List(String), places = List(Place) }
--: extends(OfGitDescribe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git describe", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitDescribe })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "describe" }, list)
	 end
	--: is_function(command.call, { List(OfGitDescribe) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitDescribe })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitDescribe })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitDescribe })
	function command.dirty(value) if value then return made({ "--dirty=" .. words.text(value) }, {  }) end return made({ "--dirty" }, {}) end
	--: is_function(command.dirty, { Optional(String) }, { OfGitDescribe })
	function command.broken(value) if value then return made({ "--broken=" .. words.text(value) }, {  }) end return made({ "--broken" }, {}) end
	--: is_function(command.broken, { Optional(String) }, { OfGitDescribe })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitDescribe })
	function command.tags() return made({ "--tags" }, {}) end
	--: is_function(command.tags, {  }, { OfGitDescribe })
	function command.contains() return made({ "--contains" }, {}) end
	--: is_function(command.contains, {  }, { OfGitDescribe })
	function command.abbrev(value) return made({ "--abbrev=" .. words.number(value) }, {  }) end
	--: is_function(command.abbrev, { Number }, { OfGitDescribe })
	function command.candidates(value) return made({ "--candidates=" .. words.number(value) }, {  }) end
	--: is_function(command.candidates, { Number }, { OfGitDescribe })
	function command.exact_match() return made({ "--exact-match" }, {}) end
	--: is_function(command.exact_match, {  }, { OfGitDescribe })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfGitDescribe })
	function command.long() return made({ "--long" }, {}) end
	--: is_function(command.long, {  }, { OfGitDescribe })
	function command.match(value) return made({ "--match", words.text(value) }, {  }) end
	--: is_function(command.match, { String }, { OfGitDescribe })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfGitDescribe })
	function command.always() return made({ "--always" }, {}) end
	--: is_function(command.always, {  }, { OfGitDescribe })
	function command.first_parent() return made({ "--first-parent" }, {}) end
	--: is_function(command.first_parent, {  }, { OfGitDescribe })
	M.describe = command
end

--: OfGitDiagnose = { is = "git diagnose", words = List(String), places = List(Place) }
--: extends(OfGitDiagnose, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git diagnose", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitDiagnose })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "diagnose" }, list)
	 end
	--: is_function(command.call, { List(OfGitDiagnose) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitDiagnose })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitDiagnose })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitDiagnose })
	function command.output_directory() return made({ "--output-directory" }, {}) end
	--: is_function(command.output_directory, {  }, { OfGitDiagnose })
	function command.suffix() return made({ "--suffix" }, {}) end
	--: is_function(command.suffix, {  }, { OfGitDiagnose })
	function command.output_directory_(value) return made({ "--output-directory", value.path }, { value }) end
	--: is_function(command.output_directory_, { Place }, { OfGitDiagnose })
	function command.suffix_(value) return made({ "--suffix", words.text(value) }, {  }) end
	--: is_function(command.suffix_, { String }, { OfGitDiagnose })
	function command.mode(value) return made({ "--mode=" .. value }, {  }) end
	--: is_function(command.mode, { OneOf("stats", "all") }, { OfGitDiagnose })
	M.diagnose = command
end

--: OfGitDiff = { is = "git diff", words = List(String), places = List(Place) }
--: extends(OfGitDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "diff" }, list)
	 end
	--: is_function(command.call, { List(OfGitDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitDiff })
	function command.cached() return made({ "--cached" }, {}) end
	--: is_function(command.cached, {  }, { OfGitDiff })
	function command.merge_base() return made({ "--merge-base" }, {}) end
	--: is_function(command.merge_base, {  }, { OfGitDiff })
	function command.no_index() return made({ "--no-index" }, {}) end
	--: is_function(command.no_index, {  }, { OfGitDiff })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitDiff })
	function command.no_patch() return made({ "--no-patch" }, {}) end
	--: is_function(command.no_patch, {  }, { OfGitDiff })
	function command.unified(value) return made({ "--unified=" .. words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfGitDiff })
	function command.output(value) return made({ "--output=" .. value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfGitDiff })
	function command.output_indicator_new(value) return made({ "--output-indicator-new=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_new, { String }, { OfGitDiff })
	function command.output_indicator_old(value) return made({ "--output-indicator-old=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_old, { String }, { OfGitDiff })
	function command.output_indicator_context(value) return made({ "--output-indicator-context=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_context, { String }, { OfGitDiff })
	function command.raw_() return made({ "--raw" }, {}) end
	--: is_function(command.raw_, {  }, { OfGitDiff })
	function command.patch_with_raw() return made({ "--patch-with-raw" }, {}) end
	--: is_function(command.patch_with_raw, {  }, { OfGitDiff })
	function command.indent_heuristic() return made({ "--indent-heuristic" }, {}) end
	--: is_function(command.indent_heuristic, {  }, { OfGitDiff })
	function command.no_indent_heuristic() return made({ "--no-indent-heuristic" }, {}) end
	--: is_function(command.no_indent_heuristic, {  }, { OfGitDiff })
	function command.minimal() return made({ "--minimal" }, {}) end
	--: is_function(command.minimal, {  }, { OfGitDiff })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfGitDiff })
	function command.histogram() return made({ "--histogram" }, {}) end
	--: is_function(command.histogram, {  }, { OfGitDiff })
	function command.anchored(value) return made({ "--anchored=" .. words.text(value) }, {  }) end
	--: is_function(command.anchored, { String }, { OfGitDiff })
	function command.diff_algorithm(value) return made({ "--diff-algorithm=" .. value }, {  }) end
	--: is_function(command.diff_algorithm, { OneOf("patience", "minimal", "histogram", "myers") }, { OfGitDiff })
	function command.stat(value) if value then return made({ "--stat=" .. words.text(value) }, {  }) end return made({ "--stat" }, {}) end
	--: is_function(command.stat, { Optional(String) }, { OfGitDiff })
	function command.compact_summary() return made({ "--compact-summary" }, {}) end
	--: is_function(command.compact_summary, {  }, { OfGitDiff })
	function command.numstat() return made({ "--numstat" }, {}) end
	--: is_function(command.numstat, {  }, { OfGitDiff })
	function command.shortstat() return made({ "--shortstat" }, {}) end
	--: is_function(command.shortstat, {  }, { OfGitDiff })
	function command.dirstat(value) if value then return made({ "--dirstat=" .. words.text(value) }, {  }) end return made({ "--dirstat" }, {}) end
	--: is_function(command.dirstat, { Optional(String) }, { OfGitDiff })
	function command.cumulative() return made({ "--cumulative" }, {}) end
	--: is_function(command.cumulative, {  }, { OfGitDiff })
	function command.dirstat_by_file(value) if value then return made({ "--dirstat-by-file=" .. words.text(value) }, {  }) end return made({ "--dirstat-by-file" }, {}) end
	--: is_function(command.dirstat_by_file, { Optional(String) }, { OfGitDiff })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfGitDiff })
	function command.patch_with_stat() return made({ "--patch-with-stat" }, {}) end
	--: is_function(command.patch_with_stat, {  }, { OfGitDiff })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitDiff })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfGitDiff })
	function command.name_status() return made({ "--name-status" }, {}) end
	--: is_function(command.name_status, {  }, { OfGitDiff })
	function command.submodule(value) if value then return made({ "--submodule=" .. words.text(value) }, {  }) end return made({ "--submodule" }, {}) end
	--: is_function(command.submodule, { Optional(String) }, { OfGitDiff })
	function command.color(value) if value then return made({ "--color=" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfGitDiff })
	function command.no_color() return made({ "--no-color" }, {}) end
	--: is_function(command.no_color, {  }, { OfGitDiff })
	function command.color_moved(value) if value then return made({ "--color-moved=" .. words.text(value) }, {  }) end return made({ "--color-moved" }, {}) end
	--: is_function(command.color_moved, { Optional(String) }, { OfGitDiff })
	function command.no_color_moved() return made({ "--no-color-moved" }, {}) end
	--: is_function(command.no_color_moved, {  }, { OfGitDiff })
	function command.color_moved_ws(value) return made({ "--color-moved-ws=" .. words.text(value) }, {  }) end
	--: is_function(command.color_moved_ws, { String }, { OfGitDiff })
	function command.no_color_moved_ws() return made({ "--no-color-moved-ws" }, {}) end
	--: is_function(command.no_color_moved_ws, {  }, { OfGitDiff })
	function command.word_diff(value) if value then return made({ "--word-diff=" .. words.text(value) }, {  }) end return made({ "--word-diff" }, {}) end
	--: is_function(command.word_diff, { Optional(String) }, { OfGitDiff })
	function command.word_diff_regex(value) return made({ "--word-diff-regex=" .. words.text(value) }, {  }) end
	--: is_function(command.word_diff_regex, { String }, { OfGitDiff })
	function command.color_words(value) if value then return made({ "--color-words=" .. words.text(value) }, {  }) end return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, { Optional(String) }, { OfGitDiff })
	function command.no_renames() return made({ "--no-renames" }, {}) end
	--: is_function(command.no_renames, {  }, { OfGitDiff })
	function command.rename_empty() return made({ "--rename-empty" }, {}) end
	--: is_function(command.rename_empty, {  }, { OfGitDiff })
	function command.no_rename_empty() return made({ "--no-rename-empty" }, {}) end
	--: is_function(command.no_rename_empty, {  }, { OfGitDiff })
	function command.check() return made({ "--check" }, {}) end
	--: is_function(command.check, {  }, { OfGitDiff })
	function command.ws_error_highlight(value) return made({ "--ws-error-highlight=" .. words.text(value) }, {  }) end
	--: is_function(command.ws_error_highlight, { String }, { OfGitDiff })
	function command.full_index() return made({ "--full-index" }, {}) end
	--: is_function(command.full_index, {  }, { OfGitDiff })
	function command.binary() return made({ "--binary" }, {}) end
	--: is_function(command.binary, {  }, { OfGitDiff })
	function command.abbrev(value) if value then return made({ "--abbrev=" .. words.number(value) }, {  }) end return made({ "--abbrev" }, {}) end
	--: is_function(command.abbrev, { Optional(Number) }, { OfGitDiff })
	function command.break_rewrites(value) if value then return made({ "--break-rewrites=" .. words.text(value) }, {  }) end return made({ "--break-rewrites" }, {}) end
	--: is_function(command.break_rewrites, { Optional(String) }, { OfGitDiff })
	function command.find_renames(value) if value then return made({ "--find-renames=" .. words.number(value) }, {  }) end return made({ "--find-renames" }, {}) end
	--: is_function(command.find_renames, { Optional(Number) }, { OfGitDiff })
	function command.find_copies(value) if value then return made({ "--find-copies=" .. words.number(value) }, {  }) end return made({ "--find-copies" }, {}) end
	--: is_function(command.find_copies, { Optional(Number) }, { OfGitDiff })
	function command.find_copies_harder() return made({ "--find-copies-harder" }, {}) end
	--: is_function(command.find_copies_harder, {  }, { OfGitDiff })
	function command.irreversible_delete() return made({ "--irreversible-delete" }, {}) end
	--: is_function(command.irreversible_delete, {  }, { OfGitDiff })
	function command.l(value) return made({ "-l" .. words.number(value) }, {  }) end
	--: is_function(command.l, { Number }, { OfGitDiff })
	function command.diff_filter(value) if value then return made({ "--diff-filter=" .. words.text(value) }, {  }) end return made({ "--diff-filter" }, {}) end
	--: is_function(command.diff_filter, { Optional(String) }, { OfGitDiff })
	function command.S(value) return made({ "-S" .. words.text(value) }, {  }) end
	--: is_function(command.S, { String }, { OfGitDiff })
	function command.G(value) return made({ "-G" .. words.text(value) }, {  }) end
	--: is_function(command.G, { String }, { OfGitDiff })
	function command.find_object(value) return made({ "--find-object=" .. words.text(value) }, {  }) end
	--: is_function(command.find_object, { String }, { OfGitDiff })
	function command.pickaxe_all() return made({ "--pickaxe-all" }, {}) end
	--: is_function(command.pickaxe_all, {  }, { OfGitDiff })
	function command.pickaxe_regex() return made({ "--pickaxe-regex" }, {}) end
	--: is_function(command.pickaxe_regex, {  }, { OfGitDiff })
	function command.O(value) return made({ "-O" .. words.text(value) }, {  }) end
	--: is_function(command.O, { String }, { OfGitDiff })
	function command.skip_to(value) return made({ "--skip-to=" .. value.path }, { value }) end
	--: is_function(command.skip_to, { Place }, { OfGitDiff })
	function command.rotate_to(value) return made({ "--rotate-to=" .. value.path }, { value }) end
	--: is_function(command.rotate_to, { Place }, { OfGitDiff })
	function command.R() return made({ "-R" }, {}) end
	--: is_function(command.R, {  }, { OfGitDiff })
	function command.relative(value) if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {}) end
	--: is_function(command.relative, { Optional(Place) }, { OfGitDiff })
	function command.no_relative() return made({ "--no-relative" }, {}) end
	--: is_function(command.no_relative, {  }, { OfGitDiff })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfGitDiff })
	function command.ignore_cr_at_eol() return made({ "--ignore-cr-at-eol" }, {}) end
	--: is_function(command.ignore_cr_at_eol, {  }, { OfGitDiff })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfGitDiff })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfGitDiff })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfGitDiff })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfGitDiff })
	function command.ignore_matching_lines(value) return made({ "--ignore-matching-lines=" .. words.text(value) }, {  }) end
	--: is_function(command.ignore_matching_lines, { String }, { OfGitDiff })
	function command.inter_hunk_context(value) return made({ "--inter-hunk-context=" .. words.number(value) }, {  }) end
	--: is_function(command.inter_hunk_context, { Number }, { OfGitDiff })
	function command.function_context() return made({ "--function-context" }, {}) end
	--: is_function(command.function_context, {  }, { OfGitDiff })
	function command.exit_code() return made({ "--exit-code" }, {}) end
	--: is_function(command.exit_code, {  }, { OfGitDiff })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitDiff })
	function command.ext_diff() return made({ "--ext-diff" }, {}) end
	--: is_function(command.ext_diff, {  }, { OfGitDiff })
	function command.no_ext_diff() return made({ "--no-ext-diff" }, {}) end
	--: is_function(command.no_ext_diff, {  }, { OfGitDiff })
	function command.textconv() return made({ "--textconv" }, {}) end
	--: is_function(command.textconv, {  }, { OfGitDiff })
	function command.no_textconv() return made({ "--no-textconv" }, {}) end
	--: is_function(command.no_textconv, {  }, { OfGitDiff })
	function command.ignore_submodules(value) if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {}) end
	--: is_function(command.ignore_submodules, { Optional(OneOf("none", "untracked", "dirty", "all")) }, { OfGitDiff })
	function command.src_prefix(value) return made({ "--src-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.src_prefix, { String }, { OfGitDiff })
	function command.dst_prefix(value) return made({ "--dst-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.dst_prefix, { String }, { OfGitDiff })
	function command.no_prefix() return made({ "--no-prefix" }, {}) end
	--: is_function(command.no_prefix, {  }, { OfGitDiff })
	function command.default_prefix() return made({ "--default-prefix" }, {}) end
	--: is_function(command.default_prefix, {  }, { OfGitDiff })
	function command.line_prefix(value) return made({ "--line-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.line_prefix, { String }, { OfGitDiff })
	function command.ita_invisible_in_index() return made({ "--ita-invisible-in-index" }, {}) end
	--: is_function(command.ita_invisible_in_index, {  }, { OfGitDiff })
	function command.max_depth(value) return made({ "--max-depth=" .. words.text(value) }, {  }) end
	--: is_function(command.max_depth, { String }, { OfGitDiff })
	function command.base() return made({ "--base" }, {}) end
	--: is_function(command.base, {  }, { OfGitDiff })
	function command.ours() return made({ "--ours" }, {}) end
	--: is_function(command.ours, {  }, { OfGitDiff })
	function command.theirs() return made({ "--theirs" }, {}) end
	--: is_function(command.theirs, {  }, { OfGitDiff })
	function command._0() return made({ "-0" }, {}) end
	--: is_function(command._0, {  }, { OfGitDiff })
	M.diff = command
end

--: OfGitDiffDiff = { is = "git diff diff", words = List(String), places = List(Place) }
--: extends(OfGitDiffDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git diff diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitDiffDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "diff", "diff" }, list)
	 end
	--: is_function(command.call, { List(OfGitDiffDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitDiffDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitDiffDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitDiffDiff })
	function command.no_index() return made({ "--no-index" }, {}) end
	--: is_function(command.no_index, {  }, { OfGitDiffDiff })
	function command.cached() return made({ "--cached" }, {}) end
	--: is_function(command.cached, {  }, { OfGitDiffDiff })
	function command.merge_base() return made({ "--merge-base" }, {}) end
	--: is_function(command.merge_base, {  }, { OfGitDiffDiff })
	M.diff_diff = command
end

--: OfGitDiffFiles = { is = "git diff-files", words = List(String), places = List(Place) }
--: extends(OfGitDiffFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git diff-files", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitDiffFiles })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "diff-files" }, list)
	 end
	--: is_function(command.call, { List(OfGitDiffFiles) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitDiffFiles })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitDiffFiles })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitDiffFiles })
	function command._0() return made({ "-0" }, {}) end
	--: is_function(command._0, {  }, { OfGitDiffFiles })
	function command._2() return made({ "-2" }, {}) end
	--: is_function(command._2, {  }, { OfGitDiffFiles })
	function command._3() return made({ "-3" }, {}) end
	--: is_function(command._3, {  }, { OfGitDiffFiles })
	function command.cc() return made({ "--cc" }, {}) end
	--: is_function(command.cc, {  }, { OfGitDiffFiles })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitDiffFiles })
	function command.no_patch() return made({ "--no-patch" }, {}) end
	--: is_function(command.no_patch, {  }, { OfGitDiffFiles })
	function command.unified(value) return made({ "--unified=" .. words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfGitDiffFiles })
	function command.output(value) return made({ "--output=" .. value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfGitDiffFiles })
	function command.output_indicator_new(value) return made({ "--output-indicator-new=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_new, { String }, { OfGitDiffFiles })
	function command.output_indicator_old(value) return made({ "--output-indicator-old=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_old, { String }, { OfGitDiffFiles })
	function command.output_indicator_context(value) return made({ "--output-indicator-context=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_context, { String }, { OfGitDiffFiles })
	function command.raw_() return made({ "--raw" }, {}) end
	--: is_function(command.raw_, {  }, { OfGitDiffFiles })
	function command.patch_with_raw() return made({ "--patch-with-raw" }, {}) end
	--: is_function(command.patch_with_raw, {  }, { OfGitDiffFiles })
	function command.indent_heuristic() return made({ "--indent-heuristic" }, {}) end
	--: is_function(command.indent_heuristic, {  }, { OfGitDiffFiles })
	function command.no_indent_heuristic() return made({ "--no-indent-heuristic" }, {}) end
	--: is_function(command.no_indent_heuristic, {  }, { OfGitDiffFiles })
	function command.minimal() return made({ "--minimal" }, {}) end
	--: is_function(command.minimal, {  }, { OfGitDiffFiles })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfGitDiffFiles })
	function command.histogram() return made({ "--histogram" }, {}) end
	--: is_function(command.histogram, {  }, { OfGitDiffFiles })
	function command.anchored(value) return made({ "--anchored=" .. words.text(value) }, {  }) end
	--: is_function(command.anchored, { String }, { OfGitDiffFiles })
	function command.diff_algorithm(value) return made({ "--diff-algorithm=" .. value }, {  }) end
	--: is_function(command.diff_algorithm, { OneOf("patience", "minimal", "histogram", "myers") }, { OfGitDiffFiles })
	function command.stat(value) if value then return made({ "--stat=" .. words.text(value) }, {  }) end return made({ "--stat" }, {}) end
	--: is_function(command.stat, { Optional(String) }, { OfGitDiffFiles })
	function command.compact_summary() return made({ "--compact-summary" }, {}) end
	--: is_function(command.compact_summary, {  }, { OfGitDiffFiles })
	function command.numstat() return made({ "--numstat" }, {}) end
	--: is_function(command.numstat, {  }, { OfGitDiffFiles })
	function command.shortstat() return made({ "--shortstat" }, {}) end
	--: is_function(command.shortstat, {  }, { OfGitDiffFiles })
	function command.dirstat(value) if value then return made({ "--dirstat=" .. words.text(value) }, {  }) end return made({ "--dirstat" }, {}) end
	--: is_function(command.dirstat, { Optional(String) }, { OfGitDiffFiles })
	function command.cumulative() return made({ "--cumulative" }, {}) end
	--: is_function(command.cumulative, {  }, { OfGitDiffFiles })
	function command.dirstat_by_file(value) if value then return made({ "--dirstat-by-file=" .. words.text(value) }, {  }) end return made({ "--dirstat-by-file" }, {}) end
	--: is_function(command.dirstat_by_file, { Optional(String) }, { OfGitDiffFiles })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfGitDiffFiles })
	function command.patch_with_stat() return made({ "--patch-with-stat" }, {}) end
	--: is_function(command.patch_with_stat, {  }, { OfGitDiffFiles })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitDiffFiles })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfGitDiffFiles })
	function command.name_status() return made({ "--name-status" }, {}) end
	--: is_function(command.name_status, {  }, { OfGitDiffFiles })
	function command.submodule(value) if value then return made({ "--submodule=" .. words.text(value) }, {  }) end return made({ "--submodule" }, {}) end
	--: is_function(command.submodule, { Optional(String) }, { OfGitDiffFiles })
	function command.color(value) if value then return made({ "--color=" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfGitDiffFiles })
	function command.no_color() return made({ "--no-color" }, {}) end
	--: is_function(command.no_color, {  }, { OfGitDiffFiles })
	function command.color_moved(value) if value then return made({ "--color-moved=" .. words.text(value) }, {  }) end return made({ "--color-moved" }, {}) end
	--: is_function(command.color_moved, { Optional(String) }, { OfGitDiffFiles })
	function command.no_color_moved() return made({ "--no-color-moved" }, {}) end
	--: is_function(command.no_color_moved, {  }, { OfGitDiffFiles })
	function command.color_moved_ws(value) return made({ "--color-moved-ws=" .. words.text(value) }, {  }) end
	--: is_function(command.color_moved_ws, { String }, { OfGitDiffFiles })
	function command.no_color_moved_ws() return made({ "--no-color-moved-ws" }, {}) end
	--: is_function(command.no_color_moved_ws, {  }, { OfGitDiffFiles })
	function command.word_diff(value) if value then return made({ "--word-diff=" .. words.text(value) }, {  }) end return made({ "--word-diff" }, {}) end
	--: is_function(command.word_diff, { Optional(String) }, { OfGitDiffFiles })
	function command.word_diff_regex(value) return made({ "--word-diff-regex=" .. words.text(value) }, {  }) end
	--: is_function(command.word_diff_regex, { String }, { OfGitDiffFiles })
	function command.color_words(value) if value then return made({ "--color-words=" .. words.text(value) }, {  }) end return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, { Optional(String) }, { OfGitDiffFiles })
	function command.no_renames() return made({ "--no-renames" }, {}) end
	--: is_function(command.no_renames, {  }, { OfGitDiffFiles })
	function command.rename_empty() return made({ "--rename-empty" }, {}) end
	--: is_function(command.rename_empty, {  }, { OfGitDiffFiles })
	function command.no_rename_empty() return made({ "--no-rename-empty" }, {}) end
	--: is_function(command.no_rename_empty, {  }, { OfGitDiffFiles })
	function command.check() return made({ "--check" }, {}) end
	--: is_function(command.check, {  }, { OfGitDiffFiles })
	function command.ws_error_highlight(value) return made({ "--ws-error-highlight=" .. words.text(value) }, {  }) end
	--: is_function(command.ws_error_highlight, { String }, { OfGitDiffFiles })
	function command.full_index() return made({ "--full-index" }, {}) end
	--: is_function(command.full_index, {  }, { OfGitDiffFiles })
	function command.binary() return made({ "--binary" }, {}) end
	--: is_function(command.binary, {  }, { OfGitDiffFiles })
	function command.abbrev(value) if value then return made({ "--abbrev=" .. words.number(value) }, {  }) end return made({ "--abbrev" }, {}) end
	--: is_function(command.abbrev, { Optional(Number) }, { OfGitDiffFiles })
	function command.break_rewrites(value) if value then return made({ "--break-rewrites=" .. words.text(value) }, {  }) end return made({ "--break-rewrites" }, {}) end
	--: is_function(command.break_rewrites, { Optional(String) }, { OfGitDiffFiles })
	function command.find_renames(value) if value then return made({ "--find-renames=" .. words.number(value) }, {  }) end return made({ "--find-renames" }, {}) end
	--: is_function(command.find_renames, { Optional(Number) }, { OfGitDiffFiles })
	function command.find_copies(value) if value then return made({ "--find-copies=" .. words.number(value) }, {  }) end return made({ "--find-copies" }, {}) end
	--: is_function(command.find_copies, { Optional(Number) }, { OfGitDiffFiles })
	function command.find_copies_harder() return made({ "--find-copies-harder" }, {}) end
	--: is_function(command.find_copies_harder, {  }, { OfGitDiffFiles })
	function command.irreversible_delete() return made({ "--irreversible-delete" }, {}) end
	--: is_function(command.irreversible_delete, {  }, { OfGitDiffFiles })
	function command.l(value) return made({ "-l" .. words.number(value) }, {  }) end
	--: is_function(command.l, { Number }, { OfGitDiffFiles })
	function command.diff_filter(value) if value then return made({ "--diff-filter=" .. words.text(value) }, {  }) end return made({ "--diff-filter" }, {}) end
	--: is_function(command.diff_filter, { Optional(String) }, { OfGitDiffFiles })
	function command.S(value) return made({ "-S" .. words.text(value) }, {  }) end
	--: is_function(command.S, { String }, { OfGitDiffFiles })
	function command.G(value) return made({ "-G" .. words.text(value) }, {  }) end
	--: is_function(command.G, { String }, { OfGitDiffFiles })
	function command.find_object(value) return made({ "--find-object=" .. words.text(value) }, {  }) end
	--: is_function(command.find_object, { String }, { OfGitDiffFiles })
	function command.pickaxe_all() return made({ "--pickaxe-all" }, {}) end
	--: is_function(command.pickaxe_all, {  }, { OfGitDiffFiles })
	function command.pickaxe_regex() return made({ "--pickaxe-regex" }, {}) end
	--: is_function(command.pickaxe_regex, {  }, { OfGitDiffFiles })
	function command.O(value) return made({ "-O" .. words.text(value) }, {  }) end
	--: is_function(command.O, { String }, { OfGitDiffFiles })
	function command.skip_to(value) return made({ "--skip-to=" .. value.path }, { value }) end
	--: is_function(command.skip_to, { Place }, { OfGitDiffFiles })
	function command.rotate_to(value) return made({ "--rotate-to=" .. value.path }, { value }) end
	--: is_function(command.rotate_to, { Place }, { OfGitDiffFiles })
	function command.R() return made({ "-R" }, {}) end
	--: is_function(command.R, {  }, { OfGitDiffFiles })
	function command.relative(value) if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {}) end
	--: is_function(command.relative, { Optional(Place) }, { OfGitDiffFiles })
	function command.no_relative() return made({ "--no-relative" }, {}) end
	--: is_function(command.no_relative, {  }, { OfGitDiffFiles })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfGitDiffFiles })
	function command.ignore_cr_at_eol() return made({ "--ignore-cr-at-eol" }, {}) end
	--: is_function(command.ignore_cr_at_eol, {  }, { OfGitDiffFiles })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfGitDiffFiles })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfGitDiffFiles })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfGitDiffFiles })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfGitDiffFiles })
	function command.ignore_matching_lines(value) return made({ "--ignore-matching-lines=" .. words.text(value) }, {  }) end
	--: is_function(command.ignore_matching_lines, { String }, { OfGitDiffFiles })
	function command.inter_hunk_context(value) return made({ "--inter-hunk-context=" .. words.number(value) }, {  }) end
	--: is_function(command.inter_hunk_context, { Number }, { OfGitDiffFiles })
	function command.function_context() return made({ "--function-context" }, {}) end
	--: is_function(command.function_context, {  }, { OfGitDiffFiles })
	function command.exit_code() return made({ "--exit-code" }, {}) end
	--: is_function(command.exit_code, {  }, { OfGitDiffFiles })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitDiffFiles })
	function command.ext_diff() return made({ "--ext-diff" }, {}) end
	--: is_function(command.ext_diff, {  }, { OfGitDiffFiles })
	function command.no_ext_diff() return made({ "--no-ext-diff" }, {}) end
	--: is_function(command.no_ext_diff, {  }, { OfGitDiffFiles })
	function command.textconv() return made({ "--textconv" }, {}) end
	--: is_function(command.textconv, {  }, { OfGitDiffFiles })
	function command.no_textconv() return made({ "--no-textconv" }, {}) end
	--: is_function(command.no_textconv, {  }, { OfGitDiffFiles })
	function command.ignore_submodules(value) if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {}) end
	--: is_function(command.ignore_submodules, { Optional(OneOf("none", "untracked", "dirty", "all")) }, { OfGitDiffFiles })
	function command.src_prefix(value) return made({ "--src-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.src_prefix, { String }, { OfGitDiffFiles })
	function command.dst_prefix(value) return made({ "--dst-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.dst_prefix, { String }, { OfGitDiffFiles })
	function command.no_prefix() return made({ "--no-prefix" }, {}) end
	--: is_function(command.no_prefix, {  }, { OfGitDiffFiles })
	function command.default_prefix() return made({ "--default-prefix" }, {}) end
	--: is_function(command.default_prefix, {  }, { OfGitDiffFiles })
	function command.line_prefix(value) return made({ "--line-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.line_prefix, { String }, { OfGitDiffFiles })
	function command.ita_invisible_in_index() return made({ "--ita-invisible-in-index" }, {}) end
	--: is_function(command.ita_invisible_in_index, {  }, { OfGitDiffFiles })
	function command.max_depth(value) return made({ "--max-depth=" .. words.text(value) }, {  }) end
	--: is_function(command.max_depth, { String }, { OfGitDiffFiles })
	function command.base() return made({ "--base" }, {}) end
	--: is_function(command.base, {  }, { OfGitDiffFiles })
	function command.ours() return made({ "--ours" }, {}) end
	--: is_function(command.ours, {  }, { OfGitDiffFiles })
	function command.theirs() return made({ "--theirs" }, {}) end
	--: is_function(command.theirs, {  }, { OfGitDiffFiles })
	function command.cc_() return made({ "--cc" }, {}) end
	--: is_function(command.cc_, {  }, { OfGitDiffFiles })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGitDiffFiles })
	M.diff_files = command
end

--: OfGitDiffIndex = { is = "git diff-index", words = List(String), places = List(Place) }
--: extends(OfGitDiffIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git diff-index", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitDiffIndex })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "diff-index" }, list)
	 end
	--: is_function(command.call, { List(OfGitDiffIndex) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitDiffIndex })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitDiffIndex })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitDiffIndex })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitDiffIndex })
	function command.no_patch() return made({ "--no-patch" }, {}) end
	--: is_function(command.no_patch, {  }, { OfGitDiffIndex })
	function command.unified(value) return made({ "--unified=" .. words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfGitDiffIndex })
	function command.output(value) return made({ "--output=" .. value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfGitDiffIndex })
	function command.output_indicator_new(value) return made({ "--output-indicator-new=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_new, { String }, { OfGitDiffIndex })
	function command.output_indicator_old(value) return made({ "--output-indicator-old=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_old, { String }, { OfGitDiffIndex })
	function command.output_indicator_context(value) return made({ "--output-indicator-context=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_context, { String }, { OfGitDiffIndex })
	function command.raw_() return made({ "--raw" }, {}) end
	--: is_function(command.raw_, {  }, { OfGitDiffIndex })
	function command.patch_with_raw() return made({ "--patch-with-raw" }, {}) end
	--: is_function(command.patch_with_raw, {  }, { OfGitDiffIndex })
	function command.indent_heuristic() return made({ "--indent-heuristic" }, {}) end
	--: is_function(command.indent_heuristic, {  }, { OfGitDiffIndex })
	function command.no_indent_heuristic() return made({ "--no-indent-heuristic" }, {}) end
	--: is_function(command.no_indent_heuristic, {  }, { OfGitDiffIndex })
	function command.minimal() return made({ "--minimal" }, {}) end
	--: is_function(command.minimal, {  }, { OfGitDiffIndex })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfGitDiffIndex })
	function command.histogram() return made({ "--histogram" }, {}) end
	--: is_function(command.histogram, {  }, { OfGitDiffIndex })
	function command.anchored(value) return made({ "--anchored=" .. words.text(value) }, {  }) end
	--: is_function(command.anchored, { String }, { OfGitDiffIndex })
	function command.diff_algorithm(value) return made({ "--diff-algorithm=" .. value }, {  }) end
	--: is_function(command.diff_algorithm, { OneOf("patience", "minimal", "histogram", "myers") }, { OfGitDiffIndex })
	function command.stat(value) if value then return made({ "--stat=" .. words.text(value) }, {  }) end return made({ "--stat" }, {}) end
	--: is_function(command.stat, { Optional(String) }, { OfGitDiffIndex })
	function command.compact_summary() return made({ "--compact-summary" }, {}) end
	--: is_function(command.compact_summary, {  }, { OfGitDiffIndex })
	function command.numstat() return made({ "--numstat" }, {}) end
	--: is_function(command.numstat, {  }, { OfGitDiffIndex })
	function command.shortstat() return made({ "--shortstat" }, {}) end
	--: is_function(command.shortstat, {  }, { OfGitDiffIndex })
	function command.dirstat(value) if value then return made({ "--dirstat=" .. words.text(value) }, {  }) end return made({ "--dirstat" }, {}) end
	--: is_function(command.dirstat, { Optional(String) }, { OfGitDiffIndex })
	function command.cumulative() return made({ "--cumulative" }, {}) end
	--: is_function(command.cumulative, {  }, { OfGitDiffIndex })
	function command.dirstat_by_file(value) if value then return made({ "--dirstat-by-file=" .. words.text(value) }, {  }) end return made({ "--dirstat-by-file" }, {}) end
	--: is_function(command.dirstat_by_file, { Optional(String) }, { OfGitDiffIndex })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfGitDiffIndex })
	function command.patch_with_stat() return made({ "--patch-with-stat" }, {}) end
	--: is_function(command.patch_with_stat, {  }, { OfGitDiffIndex })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitDiffIndex })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfGitDiffIndex })
	function command.name_status() return made({ "--name-status" }, {}) end
	--: is_function(command.name_status, {  }, { OfGitDiffIndex })
	function command.submodule(value) if value then return made({ "--submodule=" .. words.text(value) }, {  }) end return made({ "--submodule" }, {}) end
	--: is_function(command.submodule, { Optional(String) }, { OfGitDiffIndex })
	function command.color(value) if value then return made({ "--color=" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfGitDiffIndex })
	function command.no_color() return made({ "--no-color" }, {}) end
	--: is_function(command.no_color, {  }, { OfGitDiffIndex })
	function command.color_moved(value) if value then return made({ "--color-moved=" .. words.text(value) }, {  }) end return made({ "--color-moved" }, {}) end
	--: is_function(command.color_moved, { Optional(String) }, { OfGitDiffIndex })
	function command.no_color_moved() return made({ "--no-color-moved" }, {}) end
	--: is_function(command.no_color_moved, {  }, { OfGitDiffIndex })
	function command.color_moved_ws(value) return made({ "--color-moved-ws=" .. words.text(value) }, {  }) end
	--: is_function(command.color_moved_ws, { String }, { OfGitDiffIndex })
	function command.no_color_moved_ws() return made({ "--no-color-moved-ws" }, {}) end
	--: is_function(command.no_color_moved_ws, {  }, { OfGitDiffIndex })
	function command.word_diff(value) if value then return made({ "--word-diff=" .. words.text(value) }, {  }) end return made({ "--word-diff" }, {}) end
	--: is_function(command.word_diff, { Optional(String) }, { OfGitDiffIndex })
	function command.word_diff_regex(value) return made({ "--word-diff-regex=" .. words.text(value) }, {  }) end
	--: is_function(command.word_diff_regex, { String }, { OfGitDiffIndex })
	function command.color_words(value) if value then return made({ "--color-words=" .. words.text(value) }, {  }) end return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, { Optional(String) }, { OfGitDiffIndex })
	function command.no_renames() return made({ "--no-renames" }, {}) end
	--: is_function(command.no_renames, {  }, { OfGitDiffIndex })
	function command.rename_empty() return made({ "--rename-empty" }, {}) end
	--: is_function(command.rename_empty, {  }, { OfGitDiffIndex })
	function command.no_rename_empty() return made({ "--no-rename-empty" }, {}) end
	--: is_function(command.no_rename_empty, {  }, { OfGitDiffIndex })
	function command.check() return made({ "--check" }, {}) end
	--: is_function(command.check, {  }, { OfGitDiffIndex })
	function command.ws_error_highlight(value) return made({ "--ws-error-highlight=" .. words.text(value) }, {  }) end
	--: is_function(command.ws_error_highlight, { String }, { OfGitDiffIndex })
	function command.full_index() return made({ "--full-index" }, {}) end
	--: is_function(command.full_index, {  }, { OfGitDiffIndex })
	function command.binary() return made({ "--binary" }, {}) end
	--: is_function(command.binary, {  }, { OfGitDiffIndex })
	function command.abbrev(value) if value then return made({ "--abbrev=" .. words.number(value) }, {  }) end return made({ "--abbrev" }, {}) end
	--: is_function(command.abbrev, { Optional(Number) }, { OfGitDiffIndex })
	function command.break_rewrites(value) if value then return made({ "--break-rewrites=" .. words.text(value) }, {  }) end return made({ "--break-rewrites" }, {}) end
	--: is_function(command.break_rewrites, { Optional(String) }, { OfGitDiffIndex })
	function command.find_renames(value) if value then return made({ "--find-renames=" .. words.number(value) }, {  }) end return made({ "--find-renames" }, {}) end
	--: is_function(command.find_renames, { Optional(Number) }, { OfGitDiffIndex })
	function command.find_copies(value) if value then return made({ "--find-copies=" .. words.number(value) }, {  }) end return made({ "--find-copies" }, {}) end
	--: is_function(command.find_copies, { Optional(Number) }, { OfGitDiffIndex })
	function command.find_copies_harder() return made({ "--find-copies-harder" }, {}) end
	--: is_function(command.find_copies_harder, {  }, { OfGitDiffIndex })
	function command.irreversible_delete() return made({ "--irreversible-delete" }, {}) end
	--: is_function(command.irreversible_delete, {  }, { OfGitDiffIndex })
	function command.l(value) return made({ "-l" .. words.number(value) }, {  }) end
	--: is_function(command.l, { Number }, { OfGitDiffIndex })
	function command.diff_filter(value) if value then return made({ "--diff-filter=" .. words.text(value) }, {  }) end return made({ "--diff-filter" }, {}) end
	--: is_function(command.diff_filter, { Optional(String) }, { OfGitDiffIndex })
	function command.S(value) return made({ "-S" .. words.text(value) }, {  }) end
	--: is_function(command.S, { String }, { OfGitDiffIndex })
	function command.G(value) return made({ "-G" .. words.text(value) }, {  }) end
	--: is_function(command.G, { String }, { OfGitDiffIndex })
	function command.find_object(value) return made({ "--find-object=" .. words.text(value) }, {  }) end
	--: is_function(command.find_object, { String }, { OfGitDiffIndex })
	function command.pickaxe_all() return made({ "--pickaxe-all" }, {}) end
	--: is_function(command.pickaxe_all, {  }, { OfGitDiffIndex })
	function command.pickaxe_regex() return made({ "--pickaxe-regex" }, {}) end
	--: is_function(command.pickaxe_regex, {  }, { OfGitDiffIndex })
	function command.O(value) return made({ "-O" .. words.text(value) }, {  }) end
	--: is_function(command.O, { String }, { OfGitDiffIndex })
	function command.skip_to(value) return made({ "--skip-to=" .. value.path }, { value }) end
	--: is_function(command.skip_to, { Place }, { OfGitDiffIndex })
	function command.rotate_to(value) return made({ "--rotate-to=" .. value.path }, { value }) end
	--: is_function(command.rotate_to, { Place }, { OfGitDiffIndex })
	function command.R() return made({ "-R" }, {}) end
	--: is_function(command.R, {  }, { OfGitDiffIndex })
	function command.relative(value) if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {}) end
	--: is_function(command.relative, { Optional(Place) }, { OfGitDiffIndex })
	function command.no_relative() return made({ "--no-relative" }, {}) end
	--: is_function(command.no_relative, {  }, { OfGitDiffIndex })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfGitDiffIndex })
	function command.ignore_cr_at_eol() return made({ "--ignore-cr-at-eol" }, {}) end
	--: is_function(command.ignore_cr_at_eol, {  }, { OfGitDiffIndex })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfGitDiffIndex })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfGitDiffIndex })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfGitDiffIndex })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfGitDiffIndex })
	function command.ignore_matching_lines(value) return made({ "--ignore-matching-lines=" .. words.text(value) }, {  }) end
	--: is_function(command.ignore_matching_lines, { String }, { OfGitDiffIndex })
	function command.inter_hunk_context(value) return made({ "--inter-hunk-context=" .. words.number(value) }, {  }) end
	--: is_function(command.inter_hunk_context, { Number }, { OfGitDiffIndex })
	function command.function_context() return made({ "--function-context" }, {}) end
	--: is_function(command.function_context, {  }, { OfGitDiffIndex })
	function command.exit_code() return made({ "--exit-code" }, {}) end
	--: is_function(command.exit_code, {  }, { OfGitDiffIndex })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitDiffIndex })
	function command.ext_diff() return made({ "--ext-diff" }, {}) end
	--: is_function(command.ext_diff, {  }, { OfGitDiffIndex })
	function command.no_ext_diff() return made({ "--no-ext-diff" }, {}) end
	--: is_function(command.no_ext_diff, {  }, { OfGitDiffIndex })
	function command.textconv() return made({ "--textconv" }, {}) end
	--: is_function(command.textconv, {  }, { OfGitDiffIndex })
	function command.no_textconv() return made({ "--no-textconv" }, {}) end
	--: is_function(command.no_textconv, {  }, { OfGitDiffIndex })
	function command.ignore_submodules(value) if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {}) end
	--: is_function(command.ignore_submodules, { Optional(OneOf("none", "untracked", "dirty", "all")) }, { OfGitDiffIndex })
	function command.src_prefix(value) return made({ "--src-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.src_prefix, { String }, { OfGitDiffIndex })
	function command.dst_prefix(value) return made({ "--dst-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.dst_prefix, { String }, { OfGitDiffIndex })
	function command.no_prefix() return made({ "--no-prefix" }, {}) end
	--: is_function(command.no_prefix, {  }, { OfGitDiffIndex })
	function command.default_prefix() return made({ "--default-prefix" }, {}) end
	--: is_function(command.default_prefix, {  }, { OfGitDiffIndex })
	function command.line_prefix(value) return made({ "--line-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.line_prefix, { String }, { OfGitDiffIndex })
	function command.ita_invisible_in_index() return made({ "--ita-invisible-in-index" }, {}) end
	--: is_function(command.ita_invisible_in_index, {  }, { OfGitDiffIndex })
	function command.max_depth(value) return made({ "--max-depth=" .. words.text(value) }, {  }) end
	--: is_function(command.max_depth, { String }, { OfGitDiffIndex })
	function command.cached() return made({ "--cached" }, {}) end
	--: is_function(command.cached, {  }, { OfGitDiffIndex })
	function command.merge_base() return made({ "--merge-base" }, {}) end
	--: is_function(command.merge_base, {  }, { OfGitDiffIndex })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfGitDiffIndex })
	M.diff_index = command
end

--: OfGitDiffPairs = { is = "git diff-pairs", words = List(String), places = List(Place) }
--: extends(OfGitDiffPairs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git diff-pairs", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitDiffPairs })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "diff-pairs" }, list)
	 end
	--: is_function(command.call, { List(OfGitDiffPairs) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitDiffPairs })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitDiffPairs })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitDiffPairs })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitDiffPairs })
	function command.no_patch() return made({ "--no-patch" }, {}) end
	--: is_function(command.no_patch, {  }, { OfGitDiffPairs })
	function command.unified(value) return made({ "--unified=" .. words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfGitDiffPairs })
	function command.output(value) return made({ "--output=" .. value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfGitDiffPairs })
	function command.output_indicator_new(value) return made({ "--output-indicator-new=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_new, { String }, { OfGitDiffPairs })
	function command.output_indicator_old(value) return made({ "--output-indicator-old=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_old, { String }, { OfGitDiffPairs })
	function command.output_indicator_context(value) return made({ "--output-indicator-context=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_context, { String }, { OfGitDiffPairs })
	function command.raw_() return made({ "--raw" }, {}) end
	--: is_function(command.raw_, {  }, { OfGitDiffPairs })
	function command.patch_with_raw() return made({ "--patch-with-raw" }, {}) end
	--: is_function(command.patch_with_raw, {  }, { OfGitDiffPairs })
	function command.indent_heuristic() return made({ "--indent-heuristic" }, {}) end
	--: is_function(command.indent_heuristic, {  }, { OfGitDiffPairs })
	function command.no_indent_heuristic() return made({ "--no-indent-heuristic" }, {}) end
	--: is_function(command.no_indent_heuristic, {  }, { OfGitDiffPairs })
	function command.minimal() return made({ "--minimal" }, {}) end
	--: is_function(command.minimal, {  }, { OfGitDiffPairs })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfGitDiffPairs })
	function command.histogram() return made({ "--histogram" }, {}) end
	--: is_function(command.histogram, {  }, { OfGitDiffPairs })
	function command.anchored(value) return made({ "--anchored=" .. words.text(value) }, {  }) end
	--: is_function(command.anchored, { String }, { OfGitDiffPairs })
	function command.diff_algorithm(value) return made({ "--diff-algorithm=" .. value }, {  }) end
	--: is_function(command.diff_algorithm, { OneOf("patience", "minimal", "histogram", "myers") }, { OfGitDiffPairs })
	function command.stat(value) if value then return made({ "--stat=" .. words.text(value) }, {  }) end return made({ "--stat" }, {}) end
	--: is_function(command.stat, { Optional(String) }, { OfGitDiffPairs })
	function command.compact_summary() return made({ "--compact-summary" }, {}) end
	--: is_function(command.compact_summary, {  }, { OfGitDiffPairs })
	function command.numstat() return made({ "--numstat" }, {}) end
	--: is_function(command.numstat, {  }, { OfGitDiffPairs })
	function command.shortstat() return made({ "--shortstat" }, {}) end
	--: is_function(command.shortstat, {  }, { OfGitDiffPairs })
	function command.dirstat(value) if value then return made({ "--dirstat=" .. words.text(value) }, {  }) end return made({ "--dirstat" }, {}) end
	--: is_function(command.dirstat, { Optional(String) }, { OfGitDiffPairs })
	function command.cumulative() return made({ "--cumulative" }, {}) end
	--: is_function(command.cumulative, {  }, { OfGitDiffPairs })
	function command.dirstat_by_file(value) if value then return made({ "--dirstat-by-file=" .. words.text(value) }, {  }) end return made({ "--dirstat-by-file" }, {}) end
	--: is_function(command.dirstat_by_file, { Optional(String) }, { OfGitDiffPairs })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfGitDiffPairs })
	function command.patch_with_stat() return made({ "--patch-with-stat" }, {}) end
	--: is_function(command.patch_with_stat, {  }, { OfGitDiffPairs })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitDiffPairs })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfGitDiffPairs })
	function command.name_status() return made({ "--name-status" }, {}) end
	--: is_function(command.name_status, {  }, { OfGitDiffPairs })
	function command.submodule(value) if value then return made({ "--submodule=" .. words.text(value) }, {  }) end return made({ "--submodule" }, {}) end
	--: is_function(command.submodule, { Optional(String) }, { OfGitDiffPairs })
	function command.color(value) if value then return made({ "--color=" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfGitDiffPairs })
	function command.no_color() return made({ "--no-color" }, {}) end
	--: is_function(command.no_color, {  }, { OfGitDiffPairs })
	function command.color_moved(value) if value then return made({ "--color-moved=" .. words.text(value) }, {  }) end return made({ "--color-moved" }, {}) end
	--: is_function(command.color_moved, { Optional(String) }, { OfGitDiffPairs })
	function command.no_color_moved() return made({ "--no-color-moved" }, {}) end
	--: is_function(command.no_color_moved, {  }, { OfGitDiffPairs })
	function command.color_moved_ws(value) return made({ "--color-moved-ws=" .. words.text(value) }, {  }) end
	--: is_function(command.color_moved_ws, { String }, { OfGitDiffPairs })
	function command.no_color_moved_ws() return made({ "--no-color-moved-ws" }, {}) end
	--: is_function(command.no_color_moved_ws, {  }, { OfGitDiffPairs })
	function command.word_diff(value) if value then return made({ "--word-diff=" .. words.text(value) }, {  }) end return made({ "--word-diff" }, {}) end
	--: is_function(command.word_diff, { Optional(String) }, { OfGitDiffPairs })
	function command.word_diff_regex(value) return made({ "--word-diff-regex=" .. words.text(value) }, {  }) end
	--: is_function(command.word_diff_regex, { String }, { OfGitDiffPairs })
	function command.color_words(value) if value then return made({ "--color-words=" .. words.text(value) }, {  }) end return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, { Optional(String) }, { OfGitDiffPairs })
	function command.no_renames() return made({ "--no-renames" }, {}) end
	--: is_function(command.no_renames, {  }, { OfGitDiffPairs })
	function command.rename_empty() return made({ "--rename-empty" }, {}) end
	--: is_function(command.rename_empty, {  }, { OfGitDiffPairs })
	function command.no_rename_empty() return made({ "--no-rename-empty" }, {}) end
	--: is_function(command.no_rename_empty, {  }, { OfGitDiffPairs })
	function command.check() return made({ "--check" }, {}) end
	--: is_function(command.check, {  }, { OfGitDiffPairs })
	function command.ws_error_highlight(value) return made({ "--ws-error-highlight=" .. words.text(value) }, {  }) end
	--: is_function(command.ws_error_highlight, { String }, { OfGitDiffPairs })
	function command.full_index() return made({ "--full-index" }, {}) end
	--: is_function(command.full_index, {  }, { OfGitDiffPairs })
	function command.binary() return made({ "--binary" }, {}) end
	--: is_function(command.binary, {  }, { OfGitDiffPairs })
	function command.abbrev(value) if value then return made({ "--abbrev=" .. words.number(value) }, {  }) end return made({ "--abbrev" }, {}) end
	--: is_function(command.abbrev, { Optional(Number) }, { OfGitDiffPairs })
	function command.break_rewrites(value) if value then return made({ "--break-rewrites=" .. words.text(value) }, {  }) end return made({ "--break-rewrites" }, {}) end
	--: is_function(command.break_rewrites, { Optional(String) }, { OfGitDiffPairs })
	function command.find_renames(value) if value then return made({ "--find-renames=" .. words.number(value) }, {  }) end return made({ "--find-renames" }, {}) end
	--: is_function(command.find_renames, { Optional(Number) }, { OfGitDiffPairs })
	function command.find_copies(value) if value then return made({ "--find-copies=" .. words.number(value) }, {  }) end return made({ "--find-copies" }, {}) end
	--: is_function(command.find_copies, { Optional(Number) }, { OfGitDiffPairs })
	function command.find_copies_harder() return made({ "--find-copies-harder" }, {}) end
	--: is_function(command.find_copies_harder, {  }, { OfGitDiffPairs })
	function command.irreversible_delete() return made({ "--irreversible-delete" }, {}) end
	--: is_function(command.irreversible_delete, {  }, { OfGitDiffPairs })
	function command.l(value) return made({ "-l" .. words.number(value) }, {  }) end
	--: is_function(command.l, { Number }, { OfGitDiffPairs })
	function command.diff_filter(value) if value then return made({ "--diff-filter=" .. words.text(value) }, {  }) end return made({ "--diff-filter" }, {}) end
	--: is_function(command.diff_filter, { Optional(String) }, { OfGitDiffPairs })
	function command.S(value) return made({ "-S" .. words.text(value) }, {  }) end
	--: is_function(command.S, { String }, { OfGitDiffPairs })
	function command.G(value) return made({ "-G" .. words.text(value) }, {  }) end
	--: is_function(command.G, { String }, { OfGitDiffPairs })
	function command.find_object(value) return made({ "--find-object=" .. words.text(value) }, {  }) end
	--: is_function(command.find_object, { String }, { OfGitDiffPairs })
	function command.pickaxe_all() return made({ "--pickaxe-all" }, {}) end
	--: is_function(command.pickaxe_all, {  }, { OfGitDiffPairs })
	function command.pickaxe_regex() return made({ "--pickaxe-regex" }, {}) end
	--: is_function(command.pickaxe_regex, {  }, { OfGitDiffPairs })
	function command.O(value) return made({ "-O" .. words.text(value) }, {  }) end
	--: is_function(command.O, { String }, { OfGitDiffPairs })
	function command.skip_to(value) return made({ "--skip-to=" .. value.path }, { value }) end
	--: is_function(command.skip_to, { Place }, { OfGitDiffPairs })
	function command.rotate_to(value) return made({ "--rotate-to=" .. value.path }, { value }) end
	--: is_function(command.rotate_to, { Place }, { OfGitDiffPairs })
	function command.R() return made({ "-R" }, {}) end
	--: is_function(command.R, {  }, { OfGitDiffPairs })
	function command.relative(value) if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {}) end
	--: is_function(command.relative, { Optional(Place) }, { OfGitDiffPairs })
	function command.no_relative() return made({ "--no-relative" }, {}) end
	--: is_function(command.no_relative, {  }, { OfGitDiffPairs })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfGitDiffPairs })
	function command.ignore_cr_at_eol() return made({ "--ignore-cr-at-eol" }, {}) end
	--: is_function(command.ignore_cr_at_eol, {  }, { OfGitDiffPairs })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfGitDiffPairs })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfGitDiffPairs })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfGitDiffPairs })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfGitDiffPairs })
	function command.ignore_matching_lines(value) return made({ "--ignore-matching-lines=" .. words.text(value) }, {  }) end
	--: is_function(command.ignore_matching_lines, { String }, { OfGitDiffPairs })
	function command.inter_hunk_context(value) return made({ "--inter-hunk-context=" .. words.number(value) }, {  }) end
	--: is_function(command.inter_hunk_context, { Number }, { OfGitDiffPairs })
	function command.function_context() return made({ "--function-context" }, {}) end
	--: is_function(command.function_context, {  }, { OfGitDiffPairs })
	function command.exit_code() return made({ "--exit-code" }, {}) end
	--: is_function(command.exit_code, {  }, { OfGitDiffPairs })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitDiffPairs })
	function command.ext_diff() return made({ "--ext-diff" }, {}) end
	--: is_function(command.ext_diff, {  }, { OfGitDiffPairs })
	function command.no_ext_diff() return made({ "--no-ext-diff" }, {}) end
	--: is_function(command.no_ext_diff, {  }, { OfGitDiffPairs })
	function command.textconv() return made({ "--textconv" }, {}) end
	--: is_function(command.textconv, {  }, { OfGitDiffPairs })
	function command.no_textconv() return made({ "--no-textconv" }, {}) end
	--: is_function(command.no_textconv, {  }, { OfGitDiffPairs })
	function command.ignore_submodules(value) if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {}) end
	--: is_function(command.ignore_submodules, { Optional(OneOf("none", "untracked", "dirty", "all")) }, { OfGitDiffPairs })
	function command.src_prefix(value) return made({ "--src-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.src_prefix, { String }, { OfGitDiffPairs })
	function command.dst_prefix(value) return made({ "--dst-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.dst_prefix, { String }, { OfGitDiffPairs })
	function command.no_prefix() return made({ "--no-prefix" }, {}) end
	--: is_function(command.no_prefix, {  }, { OfGitDiffPairs })
	function command.default_prefix() return made({ "--default-prefix" }, {}) end
	--: is_function(command.default_prefix, {  }, { OfGitDiffPairs })
	function command.line_prefix(value) return made({ "--line-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.line_prefix, { String }, { OfGitDiffPairs })
	function command.ita_invisible_in_index() return made({ "--ita-invisible-in-index" }, {}) end
	--: is_function(command.ita_invisible_in_index, {  }, { OfGitDiffPairs })
	function command.max_depth(value) return made({ "--max-depth=" .. words.text(value) }, {  }) end
	--: is_function(command.max_depth, { String }, { OfGitDiffPairs })
	M.diff_pairs = command
end

--: OfGitDiffTree = { is = "git diff-tree", words = List(String), places = List(Place) }
--: extends(OfGitDiffTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git diff-tree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitDiffTree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "diff-tree" }, list)
	 end
	--: is_function(command.call, { List(OfGitDiffTree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitDiffTree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitDiffTree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitDiffTree })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitDiffTree })
	function command.no_patch() return made({ "--no-patch" }, {}) end
	--: is_function(command.no_patch, {  }, { OfGitDiffTree })
	function command.unified(value) return made({ "--unified=" .. words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfGitDiffTree })
	function command.output(value) return made({ "--output=" .. value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfGitDiffTree })
	function command.output_indicator_new(value) return made({ "--output-indicator-new=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_new, { String }, { OfGitDiffTree })
	function command.output_indicator_old(value) return made({ "--output-indicator-old=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_old, { String }, { OfGitDiffTree })
	function command.output_indicator_context(value) return made({ "--output-indicator-context=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_context, { String }, { OfGitDiffTree })
	function command.raw_() return made({ "--raw" }, {}) end
	--: is_function(command.raw_, {  }, { OfGitDiffTree })
	function command.patch_with_raw() return made({ "--patch-with-raw" }, {}) end
	--: is_function(command.patch_with_raw, {  }, { OfGitDiffTree })
	function command.indent_heuristic() return made({ "--indent-heuristic" }, {}) end
	--: is_function(command.indent_heuristic, {  }, { OfGitDiffTree })
	function command.no_indent_heuristic() return made({ "--no-indent-heuristic" }, {}) end
	--: is_function(command.no_indent_heuristic, {  }, { OfGitDiffTree })
	function command.minimal() return made({ "--minimal" }, {}) end
	--: is_function(command.minimal, {  }, { OfGitDiffTree })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfGitDiffTree })
	function command.histogram() return made({ "--histogram" }, {}) end
	--: is_function(command.histogram, {  }, { OfGitDiffTree })
	function command.anchored(value) return made({ "--anchored=" .. words.text(value) }, {  }) end
	--: is_function(command.anchored, { String }, { OfGitDiffTree })
	function command.diff_algorithm(value) return made({ "--diff-algorithm=" .. value }, {  }) end
	--: is_function(command.diff_algorithm, { OneOf("patience", "minimal", "histogram", "myers") }, { OfGitDiffTree })
	function command.stat(value) if value then return made({ "--stat=" .. words.text(value) }, {  }) end return made({ "--stat" }, {}) end
	--: is_function(command.stat, { Optional(String) }, { OfGitDiffTree })
	function command.compact_summary() return made({ "--compact-summary" }, {}) end
	--: is_function(command.compact_summary, {  }, { OfGitDiffTree })
	function command.numstat() return made({ "--numstat" }, {}) end
	--: is_function(command.numstat, {  }, { OfGitDiffTree })
	function command.shortstat() return made({ "--shortstat" }, {}) end
	--: is_function(command.shortstat, {  }, { OfGitDiffTree })
	function command.dirstat(value) if value then return made({ "--dirstat=" .. words.text(value) }, {  }) end return made({ "--dirstat" }, {}) end
	--: is_function(command.dirstat, { Optional(String) }, { OfGitDiffTree })
	function command.cumulative() return made({ "--cumulative" }, {}) end
	--: is_function(command.cumulative, {  }, { OfGitDiffTree })
	function command.dirstat_by_file(value) if value then return made({ "--dirstat-by-file=" .. words.text(value) }, {  }) end return made({ "--dirstat-by-file" }, {}) end
	--: is_function(command.dirstat_by_file, { Optional(String) }, { OfGitDiffTree })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfGitDiffTree })
	function command.patch_with_stat() return made({ "--patch-with-stat" }, {}) end
	--: is_function(command.patch_with_stat, {  }, { OfGitDiffTree })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitDiffTree })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfGitDiffTree })
	function command.name_status() return made({ "--name-status" }, {}) end
	--: is_function(command.name_status, {  }, { OfGitDiffTree })
	function command.submodule(value) if value then return made({ "--submodule=" .. words.text(value) }, {  }) end return made({ "--submodule" }, {}) end
	--: is_function(command.submodule, { Optional(String) }, { OfGitDiffTree })
	function command.color(value) if value then return made({ "--color=" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfGitDiffTree })
	function command.no_color() return made({ "--no-color" }, {}) end
	--: is_function(command.no_color, {  }, { OfGitDiffTree })
	function command.color_moved(value) if value then return made({ "--color-moved=" .. words.text(value) }, {  }) end return made({ "--color-moved" }, {}) end
	--: is_function(command.color_moved, { Optional(String) }, { OfGitDiffTree })
	function command.no_color_moved() return made({ "--no-color-moved" }, {}) end
	--: is_function(command.no_color_moved, {  }, { OfGitDiffTree })
	function command.color_moved_ws(value) return made({ "--color-moved-ws=" .. words.text(value) }, {  }) end
	--: is_function(command.color_moved_ws, { String }, { OfGitDiffTree })
	function command.no_color_moved_ws() return made({ "--no-color-moved-ws" }, {}) end
	--: is_function(command.no_color_moved_ws, {  }, { OfGitDiffTree })
	function command.word_diff(value) if value then return made({ "--word-diff=" .. words.text(value) }, {  }) end return made({ "--word-diff" }, {}) end
	--: is_function(command.word_diff, { Optional(String) }, { OfGitDiffTree })
	function command.word_diff_regex(value) return made({ "--word-diff-regex=" .. words.text(value) }, {  }) end
	--: is_function(command.word_diff_regex, { String }, { OfGitDiffTree })
	function command.color_words(value) if value then return made({ "--color-words=" .. words.text(value) }, {  }) end return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, { Optional(String) }, { OfGitDiffTree })
	function command.no_renames() return made({ "--no-renames" }, {}) end
	--: is_function(command.no_renames, {  }, { OfGitDiffTree })
	function command.rename_empty() return made({ "--rename-empty" }, {}) end
	--: is_function(command.rename_empty, {  }, { OfGitDiffTree })
	function command.no_rename_empty() return made({ "--no-rename-empty" }, {}) end
	--: is_function(command.no_rename_empty, {  }, { OfGitDiffTree })
	function command.check() return made({ "--check" }, {}) end
	--: is_function(command.check, {  }, { OfGitDiffTree })
	function command.ws_error_highlight(value) return made({ "--ws-error-highlight=" .. words.text(value) }, {  }) end
	--: is_function(command.ws_error_highlight, { String }, { OfGitDiffTree })
	function command.full_index() return made({ "--full-index" }, {}) end
	--: is_function(command.full_index, {  }, { OfGitDiffTree })
	function command.binary() return made({ "--binary" }, {}) end
	--: is_function(command.binary, {  }, { OfGitDiffTree })
	function command.abbrev(value) if value then return made({ "--abbrev=" .. words.number(value) }, {  }) end return made({ "--abbrev" }, {}) end
	--: is_function(command.abbrev, { Optional(Number) }, { OfGitDiffTree })
	function command.break_rewrites(value) if value then return made({ "--break-rewrites=" .. words.text(value) }, {  }) end return made({ "--break-rewrites" }, {}) end
	--: is_function(command.break_rewrites, { Optional(String) }, { OfGitDiffTree })
	function command.find_renames(value) if value then return made({ "--find-renames=" .. words.number(value) }, {  }) end return made({ "--find-renames" }, {}) end
	--: is_function(command.find_renames, { Optional(Number) }, { OfGitDiffTree })
	function command.find_copies(value) if value then return made({ "--find-copies=" .. words.number(value) }, {  }) end return made({ "--find-copies" }, {}) end
	--: is_function(command.find_copies, { Optional(Number) }, { OfGitDiffTree })
	function command.find_copies_harder() return made({ "--find-copies-harder" }, {}) end
	--: is_function(command.find_copies_harder, {  }, { OfGitDiffTree })
	function command.irreversible_delete() return made({ "--irreversible-delete" }, {}) end
	--: is_function(command.irreversible_delete, {  }, { OfGitDiffTree })
	function command.l(value) return made({ "-l" .. words.number(value) }, {  }) end
	--: is_function(command.l, { Number }, { OfGitDiffTree })
	function command.diff_filter(value) if value then return made({ "--diff-filter=" .. words.text(value) }, {  }) end return made({ "--diff-filter" }, {}) end
	--: is_function(command.diff_filter, { Optional(String) }, { OfGitDiffTree })
	function command.S(value) return made({ "-S" .. words.text(value) }, {  }) end
	--: is_function(command.S, { String }, { OfGitDiffTree })
	function command.G(value) return made({ "-G" .. words.text(value) }, {  }) end
	--: is_function(command.G, { String }, { OfGitDiffTree })
	function command.find_object(value) return made({ "--find-object=" .. words.text(value) }, {  }) end
	--: is_function(command.find_object, { String }, { OfGitDiffTree })
	function command.pickaxe_all() return made({ "--pickaxe-all" }, {}) end
	--: is_function(command.pickaxe_all, {  }, { OfGitDiffTree })
	function command.pickaxe_regex() return made({ "--pickaxe-regex" }, {}) end
	--: is_function(command.pickaxe_regex, {  }, { OfGitDiffTree })
	function command.O(value) return made({ "-O" .. words.text(value) }, {  }) end
	--: is_function(command.O, { String }, { OfGitDiffTree })
	function command.skip_to(value) return made({ "--skip-to=" .. value.path }, { value }) end
	--: is_function(command.skip_to, { Place }, { OfGitDiffTree })
	function command.rotate_to(value) return made({ "--rotate-to=" .. value.path }, { value }) end
	--: is_function(command.rotate_to, { Place }, { OfGitDiffTree })
	function command.R() return made({ "-R" }, {}) end
	--: is_function(command.R, {  }, { OfGitDiffTree })
	function command.relative(value) if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {}) end
	--: is_function(command.relative, { Optional(Place) }, { OfGitDiffTree })
	function command.no_relative() return made({ "--no-relative" }, {}) end
	--: is_function(command.no_relative, {  }, { OfGitDiffTree })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfGitDiffTree })
	function command.ignore_cr_at_eol() return made({ "--ignore-cr-at-eol" }, {}) end
	--: is_function(command.ignore_cr_at_eol, {  }, { OfGitDiffTree })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfGitDiffTree })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfGitDiffTree })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfGitDiffTree })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfGitDiffTree })
	function command.ignore_matching_lines(value) return made({ "--ignore-matching-lines=" .. words.text(value) }, {  }) end
	--: is_function(command.ignore_matching_lines, { String }, { OfGitDiffTree })
	function command.inter_hunk_context(value) return made({ "--inter-hunk-context=" .. words.number(value) }, {  }) end
	--: is_function(command.inter_hunk_context, { Number }, { OfGitDiffTree })
	function command.function_context() return made({ "--function-context" }, {}) end
	--: is_function(command.function_context, {  }, { OfGitDiffTree })
	function command.exit_code() return made({ "--exit-code" }, {}) end
	--: is_function(command.exit_code, {  }, { OfGitDiffTree })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitDiffTree })
	function command.ext_diff() return made({ "--ext-diff" }, {}) end
	--: is_function(command.ext_diff, {  }, { OfGitDiffTree })
	function command.no_ext_diff() return made({ "--no-ext-diff" }, {}) end
	--: is_function(command.no_ext_diff, {  }, { OfGitDiffTree })
	function command.textconv() return made({ "--textconv" }, {}) end
	--: is_function(command.textconv, {  }, { OfGitDiffTree })
	function command.no_textconv() return made({ "--no-textconv" }, {}) end
	--: is_function(command.no_textconv, {  }, { OfGitDiffTree })
	function command.ignore_submodules(value) if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {}) end
	--: is_function(command.ignore_submodules, { Optional(OneOf("none", "untracked", "dirty", "all")) }, { OfGitDiffTree })
	function command.src_prefix(value) return made({ "--src-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.src_prefix, { String }, { OfGitDiffTree })
	function command.dst_prefix(value) return made({ "--dst-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.dst_prefix, { String }, { OfGitDiffTree })
	function command.no_prefix() return made({ "--no-prefix" }, {}) end
	--: is_function(command.no_prefix, {  }, { OfGitDiffTree })
	function command.default_prefix() return made({ "--default-prefix" }, {}) end
	--: is_function(command.default_prefix, {  }, { OfGitDiffTree })
	function command.line_prefix(value) return made({ "--line-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.line_prefix, { String }, { OfGitDiffTree })
	function command.ita_invisible_in_index() return made({ "--ita-invisible-in-index" }, {}) end
	--: is_function(command.ita_invisible_in_index, {  }, { OfGitDiffTree })
	function command.max_depth(value) return made({ "--max-depth=" .. words.text(value) }, {  }) end
	--: is_function(command.max_depth, { String }, { OfGitDiffTree })
	function command.r() return made({ "-r" }, {}) end
	--: is_function(command.r, {  }, { OfGitDiffTree })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfGitDiffTree })
	function command.root() return made({ "--root" }, {}) end
	--: is_function(command.root, {  }, { OfGitDiffTree })
	function command.merge_base() return made({ "--merge-base" }, {}) end
	--: is_function(command.merge_base, {  }, { OfGitDiffTree })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitDiffTree })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfGitDiffTree })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfGitDiffTree })
	function command.pretty(value) if value then return made({ "--pretty=" .. words.text(value) }, {  }) end return made({ "--pretty" }, {}) end
	--: is_function(command.pretty, { Optional(String) }, { OfGitDiffTree })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfGitDiffTree })
	function command.abbrev_commit() return made({ "--abbrev-commit" }, {}) end
	--: is_function(command.abbrev_commit, {  }, { OfGitDiffTree })
	function command.no_abbrev_commit() return made({ "--no-abbrev-commit" }, {}) end
	--: is_function(command.no_abbrev_commit, {  }, { OfGitDiffTree })
	function command.oneline() return made({ "--oneline" }, {}) end
	--: is_function(command.oneline, {  }, { OfGitDiffTree })
	function command.encoding(value) return made({ "--encoding=" .. words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfGitDiffTree })
	function command.expand_tabs(value) return made({ "--expand-tabs=" .. words.number(value) }, {  }) end
	--: is_function(command.expand_tabs, { Number }, { OfGitDiffTree })
	function command.expand_tabs_() return made({ "--expand-tabs" }, {}) end
	--: is_function(command.expand_tabs_, {  }, { OfGitDiffTree })
	function command.no_expand_tabs() return made({ "--no-expand-tabs" }, {}) end
	--: is_function(command.no_expand_tabs, {  }, { OfGitDiffTree })
	function command.notes(value) if value then return made({ "--notes=" .. words.text(value) }, {  }) end return made({ "--notes" }, {}) end
	--: is_function(command.notes, { Optional(String) }, { OfGitDiffTree })
	function command.no_notes() return made({ "--no-notes" }, {}) end
	--: is_function(command.no_notes, {  }, { OfGitDiffTree })
	function command.show_notes_by_default() return made({ "--show-notes-by-default" }, {}) end
	--: is_function(command.show_notes_by_default, {  }, { OfGitDiffTree })
	function command.show_notes(value) if value then return made({ "--show-notes=" .. words.text(value) }, {  }) end return made({ "--show-notes" }, {}) end
	--: is_function(command.show_notes, { Optional(String) }, { OfGitDiffTree })
	function command.standard_notes() return made({ "--standard-notes" }, {}) end
	--: is_function(command.standard_notes, {  }, { OfGitDiffTree })
	function command.no_standard_notes() return made({ "--no-standard-notes" }, {}) end
	--: is_function(command.no_standard_notes, {  }, { OfGitDiffTree })
	function command.show_signature() return made({ "--show-signature" }, {}) end
	--: is_function(command.show_signature, {  }, { OfGitDiffTree })
	function command.no_commit_id() return made({ "--no-commit-id" }, {}) end
	--: is_function(command.no_commit_id, {  }, { OfGitDiffTree })
	function command.c() return made({ "-c" }, {}) end
	--: is_function(command.c, {  }, { OfGitDiffTree })
	function command.cc() return made({ "--cc" }, {}) end
	--: is_function(command.cc, {  }, { OfGitDiffTree })
	function command.combined_all_paths() return made({ "--combined-all-paths" }, {}) end
	--: is_function(command.combined_all_paths, {  }, { OfGitDiffTree })
	function command.always() return made({ "--always" }, {}) end
	--: is_function(command.always, {  }, { OfGitDiffTree })
	M.diff_tree = command
end

--: OfGitDifftool = { is = "git difftool", words = List(String), places = List(Place) }
--: extends(OfGitDifftool, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git difftool", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitDifftool })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "difftool" }, list)
	 end
	--: is_function(command.call, { List(OfGitDifftool) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitDifftool })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitDifftool })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitDifftool })
	function command.dir_diff() return made({ "--dir-diff" }, {}) end
	--: is_function(command.dir_diff, {  }, { OfGitDifftool })
	function command.no_prompt() return made({ "--no-prompt" }, {}) end
	--: is_function(command.no_prompt, {  }, { OfGitDifftool })
	function command.prompt() return made({ "--prompt" }, {}) end
	--: is_function(command.prompt, {  }, { OfGitDifftool })
	function command.rotate_to(value) return made({ "--rotate-to=" .. value.path }, { value }) end
	--: is_function(command.rotate_to, { Place }, { OfGitDifftool })
	function command.skip_to(value) return made({ "--skip-to=" .. value.path }, { value }) end
	--: is_function(command.skip_to, { Place }, { OfGitDifftool })
	function command.tool(value) return made({ "--tool=" .. words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfGitDifftool })
	function command.tool_help() return made({ "--tool-help" }, {}) end
	--: is_function(command.tool_help, {  }, { OfGitDifftool })
	function command.symlinks() return made({ "--symlinks" }, {}) end
	--: is_function(command.symlinks, {  }, { OfGitDifftool })
	function command.no_symlinks() return made({ "--no-symlinks" }, {}) end
	--: is_function(command.no_symlinks, {  }, { OfGitDifftool })
	function command.extcmd(value) return made({ "--extcmd=" .. words.text(value) }, {  }) end
	--: is_function(command.extcmd, { String }, { OfGitDifftool })
	function command.gui() return made({ "--gui" }, {}) end
	--: is_function(command.gui, {  }, { OfGitDifftool })
	function command.no_gui() return made({ "--no-gui" }, {}) end
	--: is_function(command.no_gui, {  }, { OfGitDifftool })
	function command.trust_exit_code() return made({ "--trust-exit-code" }, {}) end
	--: is_function(command.trust_exit_code, {  }, { OfGitDifftool })
	function command.no_trust_exit_code() return made({ "--no-trust-exit-code" }, {}) end
	--: is_function(command.no_trust_exit_code, {  }, { OfGitDifftool })
	M.difftool = command
end

--: OfGitFastExport = { is = "git fast-export", words = List(String), places = List(Place) }
--: extends(OfGitFastExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git fast-export", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitFastExport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "fast-export" }, list)
	 end
	--: is_function(command.call, { List(OfGitFastExport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitFastExport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitFastExport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitFastExport })
	function command.progress(value) return made({ "--progress=" .. words.number(value) }, {  }) end
	--: is_function(command.progress, { Number }, { OfGitFastExport })
	function command.signed_tags(value) return made({ "--signed-tags=" .. value }, {  }) end
	--: is_function(command.signed_tags, { OneOf("verbatim", "warn-verbatim", "warn-strip", "strip", "abort") }, { OfGitFastExport })
	function command.signed_commits(value) return made({ "--signed-commits=" .. value }, {  }) end
	--: is_function(command.signed_commits, { OneOf("verbatim", "warn-verbatim", "warn-strip", "strip", "abort") }, { OfGitFastExport })
	function command.tag_of_filtered_object(value) return made({ "--tag-of-filtered-object=" .. value }, {  }) end
	--: is_function(command.tag_of_filtered_object, { OneOf("abort", "drop", "rewrite") }, { OfGitFastExport })
	function command.M() return made({ "-M" }, {}) end
	--: is_function(command.M, {  }, { OfGitFastExport })
	function command.C() return made({ "-C" }, {}) end
	--: is_function(command.C, {  }, { OfGitFastExport })
	function command.export_marks(value) return made({ "--export-marks=" .. value.path }, { value }) end
	--: is_function(command.export_marks, { Place }, { OfGitFastExport })
	function command.import_marks(value) return made({ "--import-marks=" .. value.path }, { value }) end
	--: is_function(command.import_marks, { Place }, { OfGitFastExport })
	function command.mark_tags() return made({ "--mark-tags" }, {}) end
	--: is_function(command.mark_tags, {  }, { OfGitFastExport })
	function command.fake_missing_tagger() return made({ "--fake-missing-tagger" }, {}) end
	--: is_function(command.fake_missing_tagger, {  }, { OfGitFastExport })
	function command.use_done_feature() return made({ "--use-done-feature" }, {}) end
	--: is_function(command.use_done_feature, {  }, { OfGitFastExport })
	function command.no_data() return made({ "--no-data" }, {}) end
	--: is_function(command.no_data, {  }, { OfGitFastExport })
	function command.full_tree() return made({ "--full-tree" }, {}) end
	--: is_function(command.full_tree, {  }, { OfGitFastExport })
	function command.anonymize() return made({ "--anonymize" }, {}) end
	--: is_function(command.anonymize, {  }, { OfGitFastExport })
	function command.anonymize_map(value) return made({ "--anonymize-map=" .. words.text(value) }, {  }) end
	--: is_function(command.anonymize_map, { String }, { OfGitFastExport })
	function command.reference_excluded_parents() return made({ "--reference-excluded-parents" }, {}) end
	--: is_function(command.reference_excluded_parents, {  }, { OfGitFastExport })
	function command.show_original_ids() return made({ "--show-original-ids" }, {}) end
	--: is_function(command.show_original_ids, {  }, { OfGitFastExport })
	function command.reencode(value) return made({ "--reencode=" .. value }, {  }) end
	--: is_function(command.reencode, { OneOf("yes", "no", "abort") }, { OfGitFastExport })
	function command.refspec() return made({ "--refspec" }, {}) end
	--: is_function(command.refspec, {  }, { OfGitFastExport })
	M.fast_export = command
end

--: OfGitFastImport = { is = "git fast-import", words = List(String), places = List(Place) }
--: extends(OfGitFastImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git fast-import", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitFastImport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "fast-import" }, list)
	 end
	--: is_function(command.call, { List(OfGitFastImport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitFastImport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitFastImport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitFastImport })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitFastImport })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitFastImport })
	function command.stats() return made({ "--stats" }, {}) end
	--: is_function(command.stats, {  }, { OfGitFastImport })
	function command.allow_unsafe_features() return made({ "--allow-unsafe-features" }, {}) end
	--: is_function(command.allow_unsafe_features, {  }, { OfGitFastImport })
	function command.signed_tags(value) return made({ "--signed-tags=" .. words.text(value) }, {  }) end
	--: is_function(command.signed_tags, { String }, { OfGitFastImport })
	function command.signed_commits(value) return made({ "--signed-commits=" .. words.text(value) }, {  }) end
	--: is_function(command.signed_commits, { String }, { OfGitFastImport })
	function command.cat_blob_fd(value) return made({ "--cat-blob-fd=" .. words.text(value) }, {  }) end
	--: is_function(command.cat_blob_fd, { String }, { OfGitFastImport })
	function command.date_format(value) return made({ "--date-format=" .. words.text(value) }, {  }) end
	--: is_function(command.date_format, { String }, { OfGitFastImport })
	function command.done() return made({ "--done" }, {}) end
	--: is_function(command.done, {  }, { OfGitFastImport })
	function command.export_marks(value) return made({ "--export-marks=" .. value.path }, { value }) end
	--: is_function(command.export_marks, { Place }, { OfGitFastImport })
	function command.import_marks(value) return made({ "--import-marks=" .. value.path }, { value }) end
	--: is_function(command.import_marks, { Place }, { OfGitFastImport })
	function command.import_marks_if_exists(value) return made({ "--import-marks-if-exists=" .. value.path }, { value }) end
	--: is_function(command.import_marks_if_exists, { Place }, { OfGitFastImport })
	function command.relative_marks() return made({ "--relative-marks" }, {}) end
	--: is_function(command.relative_marks, {  }, { OfGitFastImport })
	function command.no_relative_marks() return made({ "--no-relative-marks" }, {}) end
	--: is_function(command.no_relative_marks, {  }, { OfGitFastImport })
	function command.rewrite_submodules_from(value) return made({ "--rewrite-submodules-from=" .. words.text(value) }, {  }) end
	--: is_function(command.rewrite_submodules_from, { String }, { OfGitFastImport })
	function command.rewrite_submodules_to(value) return made({ "--rewrite-submodules-to=" .. words.text(value) }, {  }) end
	--: is_function(command.rewrite_submodules_to, { String }, { OfGitFastImport })
	function command.active_branches(value) return made({ "--active-branches=" .. words.number(value) }, {  }) end
	--: is_function(command.active_branches, { Number }, { OfGitFastImport })
	function command.big_file_threshold(value) return made({ "--big-file-threshold=" .. words.number(value) }, {  }) end
	--: is_function(command.big_file_threshold, { Number }, { OfGitFastImport })
	function command.depth(value) return made({ "--depth=" .. words.number(value) }, {  }) end
	--: is_function(command.depth, { Number }, { OfGitFastImport })
	function command.export_pack_edges(value) return made({ "--export-pack-edges=" .. value.path }, { value }) end
	--: is_function(command.export_pack_edges, { Place }, { OfGitFastImport })
	function command.max_pack_size(value) return made({ "--max-pack-size=" .. words.number(value) }, {  }) end
	--: is_function(command.max_pack_size, { Number }, { OfGitFastImport })
	M.fast_import = command
end

--: OfGitFetch = { is = "git fetch", words = List(String), places = List(Place) }
--: extends(OfGitFetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git fetch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitFetch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "fetch" }, list)
	 end
	--: is_function(command.call, { List(OfGitFetch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitFetch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitFetch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitFetch })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitFetch })
	function command.no_all() return made({ "--no-all" }, {}) end
	--: is_function(command.no_all, {  }, { OfGitFetch })
	function command.append() return made({ "--append" }, {}) end
	--: is_function(command.append, {  }, { OfGitFetch })
	function command.atomic() return made({ "--atomic" }, {}) end
	--: is_function(command.atomic, {  }, { OfGitFetch })
	function command.depth(value) return made({ "--depth=" .. words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGitFetch })
	function command.deepen(value) return made({ "--deepen=" .. words.text(value) }, {  }) end
	--: is_function(command.deepen, { String }, { OfGitFetch })
	function command.shallow_since(value) return made({ "--shallow-since=" .. words.text(value) }, {  }) end
	--: is_function(command.shallow_since, { String }, { OfGitFetch })
	function command.shallow_exclude(value) return made({ "--shallow-exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.shallow_exclude, { String }, { OfGitFetch })
	function command.unshallow() return made({ "--unshallow" }, {}) end
	--: is_function(command.unshallow, {  }, { OfGitFetch })
	function command.update_shallow() return made({ "--update-shallow" }, {}) end
	--: is_function(command.update_shallow, {  }, { OfGitFetch })
	function command.negotiation_restrict(value) return made({ "--negotiation-restrict=" .. words.text(value) }, {  }) end
	--: is_function(command.negotiation_restrict, { String }, { OfGitFetch })
	function command.negotiation_tip(value) return made({ "--negotiation-tip=" .. words.text(value) }, {  }) end
	--: is_function(command.negotiation_tip, { String }, { OfGitFetch })
	function command.negotiation_include(value) return made({ "--negotiation-include=" .. words.text(value) }, {  }) end
	--: is_function(command.negotiation_include, { String }, { OfGitFetch })
	function command.negotiate_only() return made({ "--negotiate-only" }, {}) end
	--: is_function(command.negotiate_only, {  }, { OfGitFetch })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitFetch })
	function command.porcelain() return made({ "--porcelain" }, {}) end
	--: is_function(command.porcelain, {  }, { OfGitFetch })
	function command.filter(value) return made({ "--filter=" .. words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfGitFetch })
	function command.write_fetch_head() return made({ "--write-fetch-head" }, {}) end
	--: is_function(command.write_fetch_head, {  }, { OfGitFetch })
	function command.no_write_fetch_head() return made({ "--no-write-fetch-head" }, {}) end
	--: is_function(command.no_write_fetch_head, {  }, { OfGitFetch })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitFetch })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfGitFetch })
	function command.multiple() return made({ "--multiple" }, {}) end
	--: is_function(command.multiple, {  }, { OfGitFetch })
	function command.auto_maintenance() return made({ "--auto-maintenance" }, {}) end
	--: is_function(command.auto_maintenance, {  }, { OfGitFetch })
	function command.no_auto_maintenance() return made({ "--no-auto-maintenance" }, {}) end
	--: is_function(command.no_auto_maintenance, {  }, { OfGitFetch })
	function command.auto_gc() return made({ "--auto-gc" }, {}) end
	--: is_function(command.auto_gc, {  }, { OfGitFetch })
	function command.no_auto_gc() return made({ "--no-auto-gc" }, {}) end
	--: is_function(command.no_auto_gc, {  }, { OfGitFetch })
	function command.write_commit_graph() return made({ "--write-commit-graph" }, {}) end
	--: is_function(command.write_commit_graph, {  }, { OfGitFetch })
	function command.no_write_commit_graph() return made({ "--no-write-commit-graph" }, {}) end
	--: is_function(command.no_write_commit_graph, {  }, { OfGitFetch })
	function command.prefetch() return made({ "--prefetch" }, {}) end
	--: is_function(command.prefetch, {  }, { OfGitFetch })
	function command.prune() return made({ "--prune" }, {}) end
	--: is_function(command.prune, {  }, { OfGitFetch })
	function command.prune_tags() return made({ "--prune-tags" }, {}) end
	--: is_function(command.prune_tags, {  }, { OfGitFetch })
	function command.no_tags() return made({ "--no-tags" }, {}) end
	--: is_function(command.no_tags, {  }, { OfGitFetch })
	function command.refetch() return made({ "--refetch" }, {}) end
	--: is_function(command.refetch, {  }, { OfGitFetch })
	function command.refmap(value) return made({ "--refmap=" .. words.text(value) }, {  }) end
	--: is_function(command.refmap, { String }, { OfGitFetch })
	function command.tags() return made({ "--tags" }, {}) end
	--: is_function(command.tags, {  }, { OfGitFetch })
	function command.recurse_submodules(value) if value then return made({ "--recurse-submodules=" .. value }, {  }) end return made({ "--recurse-submodules" }, {}) end
	--: is_function(command.recurse_submodules, { Optional(OneOf("yes", "on-demand", "no")) }, { OfGitFetch })
	function command.jobs(value) return made({ "--jobs=" .. words.number(value) }, {  }) end
	--: is_function(command.jobs, { Number }, { OfGitFetch })
	function command.no_recurse_submodules() return made({ "--no-recurse-submodules" }, {}) end
	--: is_function(command.no_recurse_submodules, {  }, { OfGitFetch })
	function command.set_upstream() return made({ "--set-upstream" }, {}) end
	--: is_function(command.set_upstream, {  }, { OfGitFetch })
	function command.submodule_prefix(value) return made({ "--submodule-prefix=" .. value.path }, { value }) end
	--: is_function(command.submodule_prefix, { Place }, { OfGitFetch })
	function command.recurse_submodules_default(value) return made({ "--recurse-submodules-default=" .. value }, {  }) end
	--: is_function(command.recurse_submodules_default, { OneOf("yes", "on-demand") }, { OfGitFetch })
	function command.update_head_ok() return made({ "--update-head-ok" }, {}) end
	--: is_function(command.update_head_ok, {  }, { OfGitFetch })
	function command.upload_pack(value) return made({ "--upload-pack", words.text(value) }, {  }) end
	--: is_function(command.upload_pack, { String }, { OfGitFetch })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitFetch })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitFetch })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitFetch })
	function command.server_option(value) return made({ "--server-option=" .. words.text(value) }, {  }) end
	--: is_function(command.server_option, { String }, { OfGitFetch })
	function command.show_forced_updates() return made({ "--show-forced-updates" }, {}) end
	--: is_function(command.show_forced_updates, {  }, { OfGitFetch })
	function command.no_show_forced_updates() return made({ "--no-show-forced-updates" }, {}) end
	--: is_function(command.no_show_forced_updates, {  }, { OfGitFetch })
	function command.ipv4() return made({ "--ipv4" }, {}) end
	--: is_function(command.ipv4, {  }, { OfGitFetch })
	function command.ipv6() return made({ "--ipv6" }, {}) end
	--: is_function(command.ipv6, {  }, { OfGitFetch })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitFetch })
	M.fetch = command
end

--: OfGitFetchPack = { is = "git fetch-pack", words = List(String), places = List(Place) }
--: extends(OfGitFetchPack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git fetch-pack", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitFetchPack })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "fetch-pack" }, list)
	 end
	--: is_function(command.call, { List(OfGitFetchPack) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitFetchPack })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitFetchPack })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitFetchPack })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitFetchPack })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfGitFetchPack })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitFetchPack })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitFetchPack })
	function command.quiet_() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet_, {  }, { OfGitFetchPack })
	function command.keep_() return made({ "--keep" }, {}) end
	--: is_function(command.keep_, {  }, { OfGitFetchPack })
	function command.thin() return made({ "--thin" }, {}) end
	--: is_function(command.thin, {  }, { OfGitFetchPack })
	function command.include_tag() return made({ "--include-tag" }, {}) end
	--: is_function(command.include_tag, {  }, { OfGitFetchPack })
	function command.upload_pack(value) return made({ "--upload-pack=" .. words.text(value) }, {  }) end
	--: is_function(command.upload_pack, { String }, { OfGitFetchPack })
	function command.exec(value) return made({ "--exec=" .. words.text(value) }, {  }) end
	--: is_function(command.exec, { String }, { OfGitFetchPack })
	function command.depth(value) return made({ "--depth=" .. words.number(value) }, {  }) end
	--: is_function(command.depth, { Number }, { OfGitFetchPack })
	function command.shallow_since(value) return made({ "--shallow-since=" .. words.text(value) }, {  }) end
	--: is_function(command.shallow_since, { String }, { OfGitFetchPack })
	function command.shallow_exclude(value) return made({ "--shallow-exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.shallow_exclude, { String }, { OfGitFetchPack })
	function command.deepen_relative() return made({ "--deepen-relative" }, {}) end
	--: is_function(command.deepen_relative, {  }, { OfGitFetchPack })
	function command.refetch() return made({ "--refetch" }, {}) end
	--: is_function(command.refetch, {  }, { OfGitFetchPack })
	function command.no_progress() return made({ "--no-progress" }, {}) end
	--: is_function(command.no_progress, {  }, { OfGitFetchPack })
	function command.check_self_contained_and_connected() return made({ "--check-self-contained-and-connected" }, {}) end
	--: is_function(command.check_self_contained_and_connected, {  }, { OfGitFetchPack })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfGitFetchPack })
	M.fetch_pack = command
end

--: OfGitFilterBranch = { is = "git filter-branch", words = List(String), places = List(Place) }
--: extends(OfGitFilterBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git filter-branch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitFilterBranch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "filter-branch" }, list)
	 end
	--: is_function(command.call, { List(OfGitFilterBranch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitFilterBranch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitFilterBranch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitFilterBranch })
	function command.setup(value) return made({ "--setup", words.text(value) }, {  }) end
	--: is_function(command.setup, { String }, { OfGitFilterBranch })
	function command.subdirectory_filter(value) return made({ "--subdirectory-filter", value.path }, { value }) end
	--: is_function(command.subdirectory_filter, { Place }, { OfGitFilterBranch })
	function command.env_filter(value) return made({ "--env-filter", words.text(value) }, {  }) end
	--: is_function(command.env_filter, { String }, { OfGitFilterBranch })
	function command.tree_filter(value) return made({ "--tree-filter", words.text(value) }, {  }) end
	--: is_function(command.tree_filter, { String }, { OfGitFilterBranch })
	function command.index_filter(value) return made({ "--index-filter", words.text(value) }, {  }) end
	--: is_function(command.index_filter, { String }, { OfGitFilterBranch })
	function command.parent_filter(value) return made({ "--parent-filter", words.text(value) }, {  }) end
	--: is_function(command.parent_filter, { String }, { OfGitFilterBranch })
	function command.msg_filter(value) return made({ "--msg-filter", words.text(value) }, {  }) end
	--: is_function(command.msg_filter, { String }, { OfGitFilterBranch })
	function command.commit_filter(value) return made({ "--commit-filter", words.text(value) }, {  }) end
	--: is_function(command.commit_filter, { String }, { OfGitFilterBranch })
	function command.tag_name_filter(value) return made({ "--tag-name-filter", words.text(value) }, {  }) end
	--: is_function(command.tag_name_filter, { String }, { OfGitFilterBranch })
	function command.prune_empty() return made({ "--prune-empty" }, {}) end
	--: is_function(command.prune_empty, {  }, { OfGitFilterBranch })
	function command.original(value) return made({ "--original", words.text(value) }, {  }) end
	--: is_function(command.original, { String }, { OfGitFilterBranch })
	function command.d(value) return made({ "-d", value.path }, { value }) end
	--: is_function(command.d, { Place }, { OfGitFilterBranch })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitFilterBranch })
	function command.state_branch(value) return made({ "--state-branch", words.text(value) }, {  }) end
	--: is_function(command.state_branch, { String }, { OfGitFilterBranch })
	M.filter_branch = command
end

--: OfGitFmtMergeMsg = { is = "git fmt-merge-msg", words = List(String), places = List(Place) }
--: extends(OfGitFmtMergeMsg, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git fmt-merge-msg", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitFmtMergeMsg })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "fmt-merge-msg" }, list)
	 end
	--: is_function(command.call, { List(OfGitFmtMergeMsg) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitFmtMergeMsg })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitFmtMergeMsg })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitFmtMergeMsg })
	function command.log(value) if value then return made({ "--log=" .. words.number(value) }, {  }) end return made({ "--log" }, {}) end
	--: is_function(command.log, { Optional(Number) }, { OfGitFmtMergeMsg })
	function command.no_log() return made({ "--no-log" }, {}) end
	--: is_function(command.no_log, {  }, { OfGitFmtMergeMsg })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfGitFmtMergeMsg })
	function command.no_summary() return made({ "--no-summary" }, {}) end
	--: is_function(command.no_summary, {  }, { OfGitFmtMergeMsg })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfGitFmtMergeMsg })
	function command.into_name(value) return made({ "--into-name", words.text(value) }, {  }) end
	--: is_function(command.into_name, { String }, { OfGitFmtMergeMsg })
	function command.file(value) return made({ "--file", value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfGitFmtMergeMsg })
	M.fmt_merge_msg = command
end

--: OfGitForEachRef = { is = "git for-each-ref", words = List(String), places = List(Place) }
--: extends(OfGitForEachRef, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git for-each-ref", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitForEachRef })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "for-each-ref" }, list)
	 end
	--: is_function(command.call, { List(OfGitForEachRef) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitForEachRef })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitForEachRef })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitForEachRef })
	function command.perl() return made({ "--perl" }, {}) end
	--: is_function(command.perl, {  }, { OfGitForEachRef })
	function command.python() return made({ "--python" }, {}) end
	--: is_function(command.python, {  }, { OfGitForEachRef })
	function command.tcl() return made({ "--tcl" }, {}) end
	--: is_function(command.tcl, {  }, { OfGitForEachRef })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitForEachRef })
	function command.count(value) return made({ "--count=" .. words.number(value) }, {  }) end
	--: is_function(command.count, { Number }, { OfGitForEachRef })
	function command.sort(value) return made({ "--sort=" .. words.text(value) }, {  }) end
	--: is_function(command.sort, { String }, { OfGitForEachRef })
	function command.format(value) if value then return made({ "--format=" .. words.text(value) }, {  }) end return made({ "--format" }, {}) end
	--: is_function(command.format, { Optional(String) }, { OfGitForEachRef })
	function command.color(value) if value then return made({ "--color=" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfGitForEachRef })
	function command.shell() return made({ "--shell" }, {}) end
	--: is_function(command.shell, {  }, { OfGitForEachRef })
	function command.perl_() return made({ "--perl" }, {}) end
	--: is_function(command.perl_, {  }, { OfGitForEachRef })
	function command.python_() return made({ "--python" }, {}) end
	--: is_function(command.python_, {  }, { OfGitForEachRef })
	function command.tcl_() return made({ "--tcl" }, {}) end
	--: is_function(command.tcl_, {  }, { OfGitForEachRef })
	function command.points_at(value) return made({ "--points-at=" .. words.text(value) }, {  }) end
	--: is_function(command.points_at, { String }, { OfGitForEachRef })
	function command.merged(value) if value then return made({ "--merged=" .. words.text(value) }, {  }) end return made({ "--merged" }, {}) end
	--: is_function(command.merged, { Optional(String) }, { OfGitForEachRef })
	function command.no_merged(value) if value then return made({ "--no-merged=" .. words.text(value) }, {  }) end return made({ "--no-merged" }, {}) end
	--: is_function(command.no_merged, { Optional(String) }, { OfGitForEachRef })
	function command.contains(value) if value then return made({ "--contains=" .. words.text(value) }, {  }) end return made({ "--contains" }, {}) end
	--: is_function(command.contains, { Optional(String) }, { OfGitForEachRef })
	function command.no_contains(value) if value then return made({ "--no-contains=" .. words.text(value) }, {  }) end return made({ "--no-contains" }, {}) end
	--: is_function(command.no_contains, { Optional(String) }, { OfGitForEachRef })
	function command.ignore_case() return made({ "--ignore-case" }, {}) end
	--: is_function(command.ignore_case, {  }, { OfGitForEachRef })
	function command.omit_empty() return made({ "--omit-empty" }, {}) end
	--: is_function(command.omit_empty, {  }, { OfGitForEachRef })
	function command.exclude(value) return made({ "--exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfGitForEachRef })
	function command.include_root_refs() return made({ "--include-root-refs" }, {}) end
	--: is_function(command.include_root_refs, {  }, { OfGitForEachRef })
	function command.start_after(value) return made({ "--start-after=" .. words.text(value) }, {  }) end
	--: is_function(command.start_after, { String }, { OfGitForEachRef })
	M.for_each_ref = command
end

--: OfGitForEachRepo = { is = "git for-each-repo", words = List(String), places = List(Place) }
--: extends(OfGitForEachRepo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git for-each-repo", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitForEachRepo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "for-each-repo" }, list)
	 end
	--: is_function(command.call, { List(OfGitForEachRepo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitForEachRepo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitForEachRepo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitForEachRepo })
	function command.config(value) return made({ "--config=" .. words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfGitForEachRepo })
	function command.keep_going() return made({ "--keep-going" }, {}) end
	--: is_function(command.keep_going, {  }, { OfGitForEachRepo })
	M.for_each_repo = command
end

--: OfGitFormatPatch = { is = "git format-patch", words = List(String), places = List(Place) }
--: extends(OfGitFormatPatch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git format-patch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitFormatPatch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "format-patch" }, list)
	 end
	--: is_function(command.call, { List(OfGitFormatPatch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitFormatPatch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitFormatPatch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitFormatPatch })
	function command.output_directory() return made({ "--output-directory" }, {}) end
	--: is_function(command.output_directory, {  }, { OfGitFormatPatch })
	function command.no_stat() return made({ "--no-stat" }, {}) end
	--: is_function(command.no_stat, {  }, { OfGitFormatPatch })
	function command.unified(value) return made({ "--unified=" .. words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfGitFormatPatch })
	function command.output(value) return made({ "--output=" .. value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfGitFormatPatch })
	function command.output_indicator_new(value) return made({ "--output-indicator-new=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_new, { String }, { OfGitFormatPatch })
	function command.output_indicator_old(value) return made({ "--output-indicator-old=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_old, { String }, { OfGitFormatPatch })
	function command.output_indicator_context(value) return made({ "--output-indicator-context=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_context, { String }, { OfGitFormatPatch })
	function command.indent_heuristic() return made({ "--indent-heuristic" }, {}) end
	--: is_function(command.indent_heuristic, {  }, { OfGitFormatPatch })
	function command.no_indent_heuristic() return made({ "--no-indent-heuristic" }, {}) end
	--: is_function(command.no_indent_heuristic, {  }, { OfGitFormatPatch })
	function command.minimal() return made({ "--minimal" }, {}) end
	--: is_function(command.minimal, {  }, { OfGitFormatPatch })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfGitFormatPatch })
	function command.histogram() return made({ "--histogram" }, {}) end
	--: is_function(command.histogram, {  }, { OfGitFormatPatch })
	function command.anchored(value) return made({ "--anchored=" .. words.text(value) }, {  }) end
	--: is_function(command.anchored, { String }, { OfGitFormatPatch })
	function command.diff_algorithm(value) return made({ "--diff-algorithm=" .. value }, {  }) end
	--: is_function(command.diff_algorithm, { OneOf("patience", "minimal", "histogram", "myers") }, { OfGitFormatPatch })
	function command.stat(value) if value then return made({ "--stat=" .. words.text(value) }, {  }) end return made({ "--stat" }, {}) end
	--: is_function(command.stat, { Optional(String) }, { OfGitFormatPatch })
	function command.compact_summary() return made({ "--compact-summary" }, {}) end
	--: is_function(command.compact_summary, {  }, { OfGitFormatPatch })
	function command.numstat() return made({ "--numstat" }, {}) end
	--: is_function(command.numstat, {  }, { OfGitFormatPatch })
	function command.shortstat() return made({ "--shortstat" }, {}) end
	--: is_function(command.shortstat, {  }, { OfGitFormatPatch })
	function command.dirstat(value) if value then return made({ "--dirstat=" .. words.text(value) }, {  }) end return made({ "--dirstat" }, {}) end
	--: is_function(command.dirstat, { Optional(String) }, { OfGitFormatPatch })
	function command.cumulative() return made({ "--cumulative" }, {}) end
	--: is_function(command.cumulative, {  }, { OfGitFormatPatch })
	function command.dirstat_by_file(value) if value then return made({ "--dirstat-by-file=" .. words.text(value) }, {  }) end return made({ "--dirstat-by-file" }, {}) end
	--: is_function(command.dirstat_by_file, { Optional(String) }, { OfGitFormatPatch })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfGitFormatPatch })
	function command.no_renames() return made({ "--no-renames" }, {}) end
	--: is_function(command.no_renames, {  }, { OfGitFormatPatch })
	function command.rename_empty() return made({ "--rename-empty" }, {}) end
	--: is_function(command.rename_empty, {  }, { OfGitFormatPatch })
	function command.no_rename_empty() return made({ "--no-rename-empty" }, {}) end
	--: is_function(command.no_rename_empty, {  }, { OfGitFormatPatch })
	function command.full_index() return made({ "--full-index" }, {}) end
	--: is_function(command.full_index, {  }, { OfGitFormatPatch })
	function command.binary() return made({ "--binary" }, {}) end
	--: is_function(command.binary, {  }, { OfGitFormatPatch })
	function command.abbrev(value) if value then return made({ "--abbrev=" .. words.number(value) }, {  }) end return made({ "--abbrev" }, {}) end
	--: is_function(command.abbrev, { Optional(Number) }, { OfGitFormatPatch })
	function command.break_rewrites(value) if value then return made({ "--break-rewrites=" .. words.text(value) }, {  }) end return made({ "--break-rewrites" }, {}) end
	--: is_function(command.break_rewrites, { Optional(String) }, { OfGitFormatPatch })
	function command.find_renames(value) if value then return made({ "--find-renames=" .. words.number(value) }, {  }) end return made({ "--find-renames" }, {}) end
	--: is_function(command.find_renames, { Optional(Number) }, { OfGitFormatPatch })
	function command.find_copies(value) if value then return made({ "--find-copies=" .. words.number(value) }, {  }) end return made({ "--find-copies" }, {}) end
	--: is_function(command.find_copies, { Optional(Number) }, { OfGitFormatPatch })
	function command.find_copies_harder() return made({ "--find-copies-harder" }, {}) end
	--: is_function(command.find_copies_harder, {  }, { OfGitFormatPatch })
	function command.irreversible_delete() return made({ "--irreversible-delete" }, {}) end
	--: is_function(command.irreversible_delete, {  }, { OfGitFormatPatch })
	function command.l(value) return made({ "-l" .. words.number(value) }, {  }) end
	--: is_function(command.l, { Number }, { OfGitFormatPatch })
	function command.O(value) return made({ "-O" .. words.text(value) }, {  }) end
	--: is_function(command.O, { String }, { OfGitFormatPatch })
	function command.skip_to(value) return made({ "--skip-to=" .. value.path }, { value }) end
	--: is_function(command.skip_to, { Place }, { OfGitFormatPatch })
	function command.rotate_to(value) return made({ "--rotate-to=" .. value.path }, { value }) end
	--: is_function(command.rotate_to, { Place }, { OfGitFormatPatch })
	function command.relative(value) if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {}) end
	--: is_function(command.relative, { Optional(Place) }, { OfGitFormatPatch })
	function command.no_relative() return made({ "--no-relative" }, {}) end
	--: is_function(command.no_relative, {  }, { OfGitFormatPatch })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfGitFormatPatch })
	function command.ignore_cr_at_eol() return made({ "--ignore-cr-at-eol" }, {}) end
	--: is_function(command.ignore_cr_at_eol, {  }, { OfGitFormatPatch })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfGitFormatPatch })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfGitFormatPatch })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfGitFormatPatch })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfGitFormatPatch })
	function command.ignore_matching_lines(value) return made({ "--ignore-matching-lines=" .. words.text(value) }, {  }) end
	--: is_function(command.ignore_matching_lines, { String }, { OfGitFormatPatch })
	function command.inter_hunk_context(value) return made({ "--inter-hunk-context=" .. words.number(value) }, {  }) end
	--: is_function(command.inter_hunk_context, { Number }, { OfGitFormatPatch })
	function command.function_context() return made({ "--function-context" }, {}) end
	--: is_function(command.function_context, {  }, { OfGitFormatPatch })
	function command.ext_diff() return made({ "--ext-diff" }, {}) end
	--: is_function(command.ext_diff, {  }, { OfGitFormatPatch })
	function command.no_ext_diff() return made({ "--no-ext-diff" }, {}) end
	--: is_function(command.no_ext_diff, {  }, { OfGitFormatPatch })
	function command.textconv() return made({ "--textconv" }, {}) end
	--: is_function(command.textconv, {  }, { OfGitFormatPatch })
	function command.no_textconv() return made({ "--no-textconv" }, {}) end
	--: is_function(command.no_textconv, {  }, { OfGitFormatPatch })
	function command.ignore_submodules(value) if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {}) end
	--: is_function(command.ignore_submodules, { Optional(OneOf("none", "untracked", "dirty", "all")) }, { OfGitFormatPatch })
	function command.src_prefix(value) return made({ "--src-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.src_prefix, { String }, { OfGitFormatPatch })
	function command.dst_prefix(value) return made({ "--dst-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.dst_prefix, { String }, { OfGitFormatPatch })
	function command.no_prefix() return made({ "--no-prefix" }, {}) end
	--: is_function(command.no_prefix, {  }, { OfGitFormatPatch })
	function command.default_prefix() return made({ "--default-prefix" }, {}) end
	--: is_function(command.default_prefix, {  }, { OfGitFormatPatch })
	function command.line_prefix(value) return made({ "--line-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.line_prefix, { String }, { OfGitFormatPatch })
	function command.ita_invisible_in_index() return made({ "--ita-invisible-in-index" }, {}) end
	--: is_function(command.ita_invisible_in_index, {  }, { OfGitFormatPatch })
	function command.max_depth(value) return made({ "--max-depth=" .. words.text(value) }, {  }) end
	--: is_function(command.max_depth, { String }, { OfGitFormatPatch })
	function command.output_directory_(value) return made({ "--output-directory=" .. value.path }, { value }) end
	--: is_function(command.output_directory_, { Place }, { OfGitFormatPatch })
	function command.numbered() return made({ "--numbered" }, {}) end
	--: is_function(command.numbered, {  }, { OfGitFormatPatch })
	function command.no_numbered() return made({ "--no-numbered" }, {}) end
	--: is_function(command.no_numbered, {  }, { OfGitFormatPatch })
	function command.start_number(value) return made({ "--start-number", words.number(value) }, {  }) end
	--: is_function(command.start_number, { Number }, { OfGitFormatPatch })
	function command.numbered_files() return made({ "--numbered-files" }, {}) end
	--: is_function(command.numbered_files, {  }, { OfGitFormatPatch })
	function command.keep_subject() return made({ "--keep-subject" }, {}) end
	--: is_function(command.keep_subject, {  }, { OfGitFormatPatch })
	function command.signoff() return made({ "--signoff" }, {}) end
	--: is_function(command.signoff, {  }, { OfGitFormatPatch })
	function command.stdout() return made({ "--stdout" }, {}) end
	--: is_function(command.stdout, {  }, { OfGitFormatPatch })
	function command.attach(value) if value then return made({ "--attach=" .. words.text(value) }, {  }) end return made({ "--attach" }, {}) end
	--: is_function(command.attach, { Optional(String) }, { OfGitFormatPatch })
	function command.no_attach() return made({ "--no-attach" }, {}) end
	--: is_function(command.no_attach, {  }, { OfGitFormatPatch })
	function command.inline(value) if value then return made({ "--inline=" .. words.text(value) }, {  }) end return made({ "--inline" }, {}) end
	--: is_function(command.inline, { Optional(String) }, { OfGitFormatPatch })
	function command.thread(value) if value then return made({ "--thread=" .. words.text(value) }, {  }) end return made({ "--thread" }, {}) end
	--: is_function(command.thread, { Optional(String) }, { OfGitFormatPatch })
	function command.no_thread() return made({ "--no-thread" }, {}) end
	--: is_function(command.no_thread, {  }, { OfGitFormatPatch })
	function command.in_reply_to(value) return made({ "--in-reply-to=" .. words.text(value) }, {  }) end
	--: is_function(command.in_reply_to, { String }, { OfGitFormatPatch })
	function command.ignore_if_in_upstream() return made({ "--ignore-if-in-upstream" }, {}) end
	--: is_function(command.ignore_if_in_upstream, {  }, { OfGitFormatPatch })
	function command.always() return made({ "--always" }, {}) end
	--: is_function(command.always, {  }, { OfGitFormatPatch })
	function command.cover_from_description(value) return made({ "--cover-from-description=" .. words.text(value) }, {  }) end
	--: is_function(command.cover_from_description, { String }, { OfGitFormatPatch })
	function command.description_file(value) return made({ "--description-file=" .. value.path }, { value }) end
	--: is_function(command.description_file, { Place }, { OfGitFormatPatch })
	function command.subject_prefix(value) return made({ "--subject-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.subject_prefix, { String }, { OfGitFormatPatch })
	function command.filename_max_length(value) return made({ "--filename-max-length=" .. words.number(value) }, {  }) end
	--: is_function(command.filename_max_length, { Number }, { OfGitFormatPatch })
	function command.rfc(value) if value then return made({ "--rfc=" .. words.text(value) }, {  }) end return made({ "--rfc" }, {}) end
	--: is_function(command.rfc, { Optional(String) }, { OfGitFormatPatch })
	function command.reroll_count(value) return made({ "--reroll-count=" .. words.number(value) }, {  }) end
	--: is_function(command.reroll_count, { Number }, { OfGitFormatPatch })
	function command.to(value) return made({ "--to=" .. words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfGitFormatPatch })
	function command.cc(value) return made({ "--cc=" .. words.text(value) }, {  }) end
	--: is_function(command.cc, { String }, { OfGitFormatPatch })
	function command.from() return made({ "--from" }, {}) end
	--: is_function(command.from, {  }, { OfGitFormatPatch })
	function command.from_(value) return made({ "--from=" .. words.text(value) }, {  }) end
	--: is_function(command.from_, { String }, { OfGitFormatPatch })
	function command.force_in_body_from() return made({ "--force-in-body-from" }, {}) end
	--: is_function(command.force_in_body_from, {  }, { OfGitFormatPatch })
	function command.no_force_in_body_from() return made({ "--no-force-in-body-from" }, {}) end
	--: is_function(command.no_force_in_body_from, {  }, { OfGitFormatPatch })
	function command.add_header(value) return made({ "--add-header=" .. words.text(value) }, {  }) end
	--: is_function(command.add_header, { String }, { OfGitFormatPatch })
	function command.cover_letter() return made({ "--cover-letter" }, {}) end
	--: is_function(command.cover_letter, {  }, { OfGitFormatPatch })
	function command.no_cover_letter() return made({ "--no-cover-letter" }, {}) end
	--: is_function(command.no_cover_letter, {  }, { OfGitFormatPatch })
	function command.commit_list_format(value) return made({ "--commit-list-format=" .. words.text(value) }, {  }) end
	--: is_function(command.commit_list_format, { String }, { OfGitFormatPatch })
	function command.encode_email_headers() return made({ "--encode-email-headers" }, {}) end
	--: is_function(command.encode_email_headers, {  }, { OfGitFormatPatch })
	function command.no_encode_email_headers() return made({ "--no-encode-email-headers" }, {}) end
	--: is_function(command.no_encode_email_headers, {  }, { OfGitFormatPatch })
	function command.interdiff(value) return made({ "--interdiff=" .. words.text(value) }, {  }) end
	--: is_function(command.interdiff, { String }, { OfGitFormatPatch })
	function command.range_diff(value) return made({ "--range-diff=" .. words.text(value) }, {  }) end
	--: is_function(command.range_diff, { String }, { OfGitFormatPatch })
	function command.creation_factor(value) return made({ "--creation-factor=" .. words.text(value) }, {  }) end
	--: is_function(command.creation_factor, { String }, { OfGitFormatPatch })
	function command.notes(value) if value then return made({ "--notes=" .. words.text(value) }, {  }) end return made({ "--notes" }, {}) end
	--: is_function(command.notes, { Optional(String) }, { OfGitFormatPatch })
	function command.no_notes() return made({ "--no-notes" }, {}) end
	--: is_function(command.no_notes, {  }, { OfGitFormatPatch })
	function command.signature(value) return made({ "--signature=" .. words.text(value) }, {  }) end
	--: is_function(command.signature, { String }, { OfGitFormatPatch })
	function command.no_signature() return made({ "--no-signature" }, {}) end
	--: is_function(command.no_signature, {  }, { OfGitFormatPatch })
	function command.signature_file(value) return made({ "--signature-file=" .. value.path }, { value }) end
	--: is_function(command.signature_file, { Place }, { OfGitFormatPatch })
	function command.suffix(value) return made({ "--suffix=" .. words.text(value) }, {  }) end
	--: is_function(command.suffix, { String }, { OfGitFormatPatch })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitFormatPatch })
	function command.no_binary() return made({ "--no-binary" }, {}) end
	--: is_function(command.no_binary, {  }, { OfGitFormatPatch })
	function command.zero_commit() return made({ "--zero-commit" }, {}) end
	--: is_function(command.zero_commit, {  }, { OfGitFormatPatch })
	function command.no_base() return made({ "--no-base" }, {}) end
	--: is_function(command.no_base, {  }, { OfGitFormatPatch })
	function command.base(value) if value then return made({ "--base=" .. words.text(value) }, {  }) end return made({ "--base" }, {}) end
	--: is_function(command.base, { Optional(String) }, { OfGitFormatPatch })
	function command.root() return made({ "--root" }, {}) end
	--: is_function(command.root, {  }, { OfGitFormatPatch })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitFormatPatch })
	M.format_patch = command
end

--: OfGitFsck = { is = "git fsck", words = List(String), places = List(Place) }
--: extends(OfGitFsck, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git fsck", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitFsck })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "fsck" }, list)
	 end
	--: is_function(command.call, { List(OfGitFsck) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitFsck })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitFsck })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitFsck })
	function command.unreachable() return made({ "--unreachable" }, {}) end
	--: is_function(command.unreachable, {  }, { OfGitFsck })
	function command.dangling() return made({ "--dangling" }, {}) end
	--: is_function(command.dangling, {  }, { OfGitFsck })
	function command.no_dangling() return made({ "--no-dangling" }, {}) end
	--: is_function(command.no_dangling, {  }, { OfGitFsck })
	function command.root() return made({ "--root" }, {}) end
	--: is_function(command.root, {  }, { OfGitFsck })
	function command.tags() return made({ "--tags" }, {}) end
	--: is_function(command.tags, {  }, { OfGitFsck })
	function command.cache() return made({ "--cache" }, {}) end
	--: is_function(command.cache, {  }, { OfGitFsck })
	function command.no_reflogs() return made({ "--no-reflogs" }, {}) end
	--: is_function(command.no_reflogs, {  }, { OfGitFsck })
	function command.full() return made({ "--full" }, {}) end
	--: is_function(command.full, {  }, { OfGitFsck })
	function command.connectivity_only() return made({ "--connectivity-only" }, {}) end
	--: is_function(command.connectivity_only, {  }, { OfGitFsck })
	function command.strict() return made({ "--strict" }, {}) end
	--: is_function(command.strict, {  }, { OfGitFsck })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitFsck })
	function command.lost_found() return made({ "--lost-found" }, {}) end
	--: is_function(command.lost_found, {  }, { OfGitFsck })
	function command.name_objects() return made({ "--name-objects" }, {}) end
	--: is_function(command.name_objects, {  }, { OfGitFsck })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitFsck })
	function command.no_progress() return made({ "--no-progress" }, {}) end
	--: is_function(command.no_progress, {  }, { OfGitFsck })
	function command.references() return made({ "--references" }, {}) end
	--: is_function(command.references, {  }, { OfGitFsck })
	function command.no_references() return made({ "--no-references" }, {}) end
	--: is_function(command.no_references, {  }, { OfGitFsck })
	M.fsck = command
end

--: OfGitFsckObjects = { is = "git fsck-objects", words = List(String), places = List(Place) }
--: extends(OfGitFsckObjects, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git fsck-objects", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitFsckObjects })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "fsck-objects" }, list)
	 end
	--: is_function(command.call, { List(OfGitFsckObjects) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitFsckObjects })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitFsckObjects })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitFsckObjects })
	M.fsck_objects = command
end

--: OfGitGc = { is = "git gc", words = List(String), places = List(Place) }
--: extends(OfGitGc, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git gc", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitGc })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "gc" }, list)
	 end
	--: is_function(command.call, { List(OfGitGc) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitGc })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitGc })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitGc })
	function command.aggressive() return made({ "--aggressive" }, {}) end
	--: is_function(command.aggressive, {  }, { OfGitGc })
	function command.auto() return made({ "--auto" }, {}) end
	--: is_function(command.auto, {  }, { OfGitGc })
	function command.detach() return made({ "--detach" }, {}) end
	--: is_function(command.detach, {  }, { OfGitGc })
	function command.no_detach() return made({ "--no-detach" }, {}) end
	--: is_function(command.no_detach, {  }, { OfGitGc })
	function command.cruft() return made({ "--cruft" }, {}) end
	--: is_function(command.cruft, {  }, { OfGitGc })
	function command.no_cruft() return made({ "--no-cruft" }, {}) end
	--: is_function(command.no_cruft, {  }, { OfGitGc })
	function command.max_cruft_size(value) return made({ "--max-cruft-size=" .. words.number(value) }, {  }) end
	--: is_function(command.max_cruft_size, { Number }, { OfGitGc })
	function command.expire_to(value) return made({ "--expire-to=" .. value.path }, { value }) end
	--: is_function(command.expire_to, { Place }, { OfGitGc })
	function command.prune(value) return made({ "--prune=" .. words.text(value) }, {  }) end
	--: is_function(command.prune, { String }, { OfGitGc })
	function command.no_prune() return made({ "--no-prune" }, {}) end
	--: is_function(command.no_prune, {  }, { OfGitGc })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitGc })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitGc })
	function command.keep_largest_pack() return made({ "--keep-largest-pack" }, {}) end
	--: is_function(command.keep_largest_pack, {  }, { OfGitGc })
	M.gc = command
end

--: OfGitGetTarCommitId = { is = "git get-tar-commit-id", words = List(String), places = List(Place) }
--: extends(OfGitGetTarCommitId, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git get-tar-commit-id", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitGetTarCommitId })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "get-tar-commit-id" }, list)
	 end
	--: is_function(command.call, { List(OfGitGetTarCommitId) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitGetTarCommitId })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitGetTarCommitId })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitGetTarCommitId })
	M.get_tar_commit_id = command
end

--: OfGitGrep = { is = "git grep", words = List(String), places = List(Place) }
--: extends(OfGitGrep, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git grep", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitGrep })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "grep" }, list)
	 end
	--: is_function(command.call, { List(OfGitGrep) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitGrep })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitGrep })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitGrep })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfGitGrep })
	function command.ignore_case() return made({ "--ignore-case" }, {}) end
	--: is_function(command.ignore_case, {  }, { OfGitGrep })
	function command.word_regexp() return made({ "--word-regexp" }, {}) end
	--: is_function(command.word_regexp, {  }, { OfGitGrep })
	function command.cached() return made({ "--cached" }, {}) end
	--: is_function(command.cached, {  }, { OfGitGrep })
	function command.untracked() return made({ "--untracked" }, {}) end
	--: is_function(command.untracked, {  }, { OfGitGrep })
	function command.no_index() return made({ "--no-index" }, {}) end
	--: is_function(command.no_index, {  }, { OfGitGrep })
	function command.no_exclude_standard() return made({ "--no-exclude-standard" }, {}) end
	--: is_function(command.no_exclude_standard, {  }, { OfGitGrep })
	function command.exclude_standard() return made({ "--exclude-standard" }, {}) end
	--: is_function(command.exclude_standard, {  }, { OfGitGrep })
	function command.recurse_submodules() return made({ "--recurse-submodules" }, {}) end
	--: is_function(command.recurse_submodules, {  }, { OfGitGrep })
	function command.text__() return made({ "--text" }, {}) end
	--: is_function(command.text__, {  }, { OfGitGrep })
	function command.textconv() return made({ "--textconv" }, {}) end
	--: is_function(command.textconv, {  }, { OfGitGrep })
	function command.no_textconv() return made({ "--no-textconv" }, {}) end
	--: is_function(command.no_textconv, {  }, { OfGitGrep })
	function command.ignore_case_() return made({ "--ignore-case" }, {}) end
	--: is_function(command.ignore_case_, {  }, { OfGitGrep })
	function command.I() return made({ "-I" }, {}) end
	--: is_function(command.I, {  }, { OfGitGrep })
	function command.max_depth(value) return made({ "--max-depth", words.text(value) }, {  }) end
	--: is_function(command.max_depth, { String }, { OfGitGrep })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfGitGrep })
	function command.no_recursive() return made({ "--no-recursive" }, {}) end
	--: is_function(command.no_recursive, {  }, { OfGitGrep })
	function command.word_regexp_() return made({ "--word-regexp" }, {}) end
	--: is_function(command.word_regexp_, {  }, { OfGitGrep })
	function command.invert_match() return made({ "--invert-match" }, {}) end
	--: is_function(command.invert_match, {  }, { OfGitGrep })
	function command.h() return made({ "-h" }, {}) end
	--: is_function(command.h, {  }, { OfGitGrep })
	function command.H() return made({ "-H" }, {}) end
	--: is_function(command.H, {  }, { OfGitGrep })
	function command.full_name() return made({ "--full-name" }, {}) end
	--: is_function(command.full_name, {  }, { OfGitGrep })
	function command.extended_regexp() return made({ "--extended-regexp" }, {}) end
	--: is_function(command.extended_regexp, {  }, { OfGitGrep })
	function command.basic_regexp() return made({ "--basic-regexp" }, {}) end
	--: is_function(command.basic_regexp, {  }, { OfGitGrep })
	function command.perl_regexp() return made({ "--perl-regexp" }, {}) end
	--: is_function(command.perl_regexp, {  }, { OfGitGrep })
	function command.fixed_strings() return made({ "--fixed-strings" }, {}) end
	--: is_function(command.fixed_strings, {  }, { OfGitGrep })
	function command.line_number() return made({ "--line-number" }, {}) end
	--: is_function(command.line_number, {  }, { OfGitGrep })
	function command.column() return made({ "--column" }, {}) end
	--: is_function(command.column, {  }, { OfGitGrep })
	function command.files_with_matches() return made({ "--files-with-matches" }, {}) end
	--: is_function(command.files_with_matches, {  }, { OfGitGrep })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfGitGrep })
	function command.files_without_match() return made({ "--files-without-match" }, {}) end
	--: is_function(command.files_without_match, {  }, { OfGitGrep })
	function command.open_files_in_pager(value) if value then return made({ "--open-files-in-pager=" .. words.text(value) }, {  }) end return made({ "--open-files-in-pager" }, {}) end
	--: is_function(command.open_files_in_pager, { Optional(String) }, { OfGitGrep })
	function command.null() return made({ "--null" }, {}) end
	--: is_function(command.null, {  }, { OfGitGrep })
	function command.only_matching() return made({ "--only-matching" }, {}) end
	--: is_function(command.only_matching, {  }, { OfGitGrep })
	function command.count() return made({ "--count" }, {}) end
	--: is_function(command.count, {  }, { OfGitGrep })
	function command.color(value) if value then return made({ "--color=" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfGitGrep })
	function command.no_color() return made({ "--no-color" }, {}) end
	--: is_function(command.no_color, {  }, { OfGitGrep })
	function command.break_() return made({ "--break" }, {}) end
	--: is_function(command.break_, {  }, { OfGitGrep })
	function command.heading() return made({ "--heading" }, {}) end
	--: is_function(command.heading, {  }, { OfGitGrep })
	function command.show_function() return made({ "--show-function" }, {}) end
	--: is_function(command.show_function, {  }, { OfGitGrep })
	function command.context(value) return made({ "--context", words.number(value) }, {  }) end
	--: is_function(command.context, { Number }, { OfGitGrep })
	function command.after_context(value) return made({ "--after-context", words.number(value) }, {  }) end
	--: is_function(command.after_context, { Number }, { OfGitGrep })
	function command.before_context(value) return made({ "--before-context", words.number(value) }, {  }) end
	--: is_function(command.before_context, { Number }, { OfGitGrep })
	function command.function_context() return made({ "--function-context" }, {}) end
	--: is_function(command.function_context, {  }, { OfGitGrep })
	function command.max_count(value) return made({ "--max-count", words.number(value) }, {  }) end
	--: is_function(command.max_count, { Number }, { OfGitGrep })
	function command.threads(value) return made({ "--threads", words.number(value) }, {  }) end
	--: is_function(command.threads, { Number }, { OfGitGrep })
	function command.f(value) return made({ "-f", value.path }, { value }) end
	--: is_function(command.f, { Place }, { OfGitGrep })
	function command.e() return made({ "-e" }, {}) end
	--: is_function(command.e, {  }, { OfGitGrep })
	function command.and_() return made({ "--and" }, {}) end
	--: is_function(command.and_, {  }, { OfGitGrep })
	function command.or_() return made({ "--or" }, {}) end
	--: is_function(command.or_, {  }, { OfGitGrep })
	function command.not_(value) return made({ "--not" .. words.text(value) }, {  }) end
	--: is_function(command.not_, { String }, { OfGitGrep })
	function command.all_match() return made({ "--all-match" }, {}) end
	--: is_function(command.all_match, {  }, { OfGitGrep })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitGrep })
	M.grep = command
end

--: OfGitGui = { is = "git gui", words = List(String), places = List(Place) }
--: extends(OfGitGui, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git gui", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitGui })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "gui" }, list)
	 end
	--: is_function(command.call, { List(OfGitGui) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitGui })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitGui })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitGui })
	M.gui = command
end

--: OfGitHashObject = { is = "git hash-object", words = List(String), places = List(Place) }
--: extends(OfGitHashObject, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git hash-object", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitHashObject })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "hash-object" }, list)
	 end
	--: is_function(command.call, { List(OfGitHashObject) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitHashObject })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitHashObject })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitHashObject })
	function command.t(value) return made({ "-t", words.text(value) }, {  }) end
	--: is_function(command.t, { String }, { OfGitHashObject })
	function command.w() return made({ "-w" }, {}) end
	--: is_function(command.w, {  }, { OfGitHashObject })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitHashObject })
	function command.stdin_paths() return made({ "--stdin-paths" }, {}) end
	--: is_function(command.stdin_paths, {  }, { OfGitHashObject })
	function command.path_(value) return made({ "--path=" .. value.path }, { value }) end
	--: is_function(command.path_, { Place }, { OfGitHashObject })
	function command.no_filters() return made({ "--no-filters" }, {}) end
	--: is_function(command.no_filters, {  }, { OfGitHashObject })
	function command.literally() return made({ "--literally" }, {}) end
	--: is_function(command.literally, {  }, { OfGitHashObject })
	M.hash_object = command
end

--: OfGitHelp = { is = "git help", words = List(String), places = List(Place) }
--: extends(OfGitHelp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git help", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitHelp })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "help" }, list)
	 end
	--: is_function(command.call, { List(OfGitHelp) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitHelp })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitHelp })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitHelp })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitHelp })
	function command.info() return made({ "--info" }, {}) end
	--: is_function(command.info, {  }, { OfGitHelp })
	function command.man() return made({ "--man" }, {}) end
	--: is_function(command.man, {  }, { OfGitHelp })
	function command.web() return made({ "--web" }, {}) end
	--: is_function(command.web, {  }, { OfGitHelp })
	function command.guides() return made({ "--guides" }, {}) end
	--: is_function(command.guides, {  }, { OfGitHelp })
	function command.config() return made({ "--config" }, {}) end
	--: is_function(command.config, {  }, { OfGitHelp })
	function command.all_() return made({ "--all" }, {}) end
	--: is_function(command.all_, {  }, { OfGitHelp })
	function command.no_external_commands() return made({ "--no-external-commands" }, {}) end
	--: is_function(command.no_external_commands, {  }, { OfGitHelp })
	function command.no_aliases() return made({ "--no-aliases" }, {}) end
	--: is_function(command.no_aliases, {  }, { OfGitHelp })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitHelp })
	function command.config_() return made({ "--config" }, {}) end
	--: is_function(command.config_, {  }, { OfGitHelp })
	function command.guides_() return made({ "--guides" }, {}) end
	--: is_function(command.guides_, {  }, { OfGitHelp })
	function command.user_interfaces() return made({ "--user-interfaces" }, {}) end
	--: is_function(command.user_interfaces, {  }, { OfGitHelp })
	function command.developer_interfaces() return made({ "--developer-interfaces" }, {}) end
	--: is_function(command.developer_interfaces, {  }, { OfGitHelp })
	function command.info_() return made({ "--info" }, {}) end
	--: is_function(command.info_, {  }, { OfGitHelp })
	function command.man_() return made({ "--man" }, {}) end
	--: is_function(command.man_, {  }, { OfGitHelp })
	function command.web_() return made({ "--web" }, {}) end
	--: is_function(command.web_, {  }, { OfGitHelp })
	M.help = command
end

--: OfGitHistory = { is = "git history", words = List(String), places = List(Place) }
--: extends(OfGitHistory, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git history", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitHistory })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "history" }, list)
	 end
	--: is_function(command.call, { List(OfGitHistory) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitHistory })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitHistory })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitHistory })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitHistory })
	function command.reedit_message() return made({ "--reedit-message" }, {}) end
	--: is_function(command.reedit_message, {  }, { OfGitHistory })
	function command.empty(value) return made({ "--empty=" .. value }, {  }) end
	--: is_function(command.empty, { OneOf("drop", "keep", "abort") }, { OfGitHistory })
	function command.update_refs(value) return made({ "--update-refs=" .. value }, {  }) end
	--: is_function(command.update_refs, { OneOf("branches", "head") }, { OfGitHistory })
	M.history = command
end

--: OfGitHistoryDrop = { is = "git history drop", words = List(String), places = List(Place) }
--: extends(OfGitHistoryDrop, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git history drop", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitHistoryDrop })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "history", "drop" }, list)
	 end
	--: is_function(command.call, { List(OfGitHistoryDrop) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitHistoryDrop })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitHistoryDrop })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitHistoryDrop })
	M.history_drop = command
end

--: OfGitHistoryFixup = { is = "git history fixup", words = List(String), places = List(Place) }
--: extends(OfGitHistoryFixup, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git history fixup", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitHistoryFixup })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "history", "fixup" }, list)
	 end
	--: is_function(command.call, { List(OfGitHistoryFixup) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitHistoryFixup })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitHistoryFixup })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitHistoryFixup })
	M.history_fixup = command
end

--: OfGitHistoryReword = { is = "git history reword", words = List(String), places = List(Place) }
--: extends(OfGitHistoryReword, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git history reword", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitHistoryReword })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "history", "reword" }, list)
	 end
	--: is_function(command.call, { List(OfGitHistoryReword) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitHistoryReword })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitHistoryReword })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitHistoryReword })
	M.history_reword = command
end

--: OfGitHistorySplit = { is = "git history split", words = List(String), places = List(Place) }
--: extends(OfGitHistorySplit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git history split", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitHistorySplit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "history", "split" }, list)
	 end
	--: is_function(command.call, { List(OfGitHistorySplit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitHistorySplit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitHistorySplit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitHistorySplit })
	M.history_split = command
end

--: OfGitHook = { is = "git hook", words = List(String), places = List(Place) }
--: extends(OfGitHook, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git hook", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitHook })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "hook" }, list)
	 end
	--: is_function(command.call, { List(OfGitHook) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitHook })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitHook })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitHook })
	function command.jobs() return made({ "--jobs" }, {}) end
	--: is_function(command.jobs, {  }, { OfGitHook })
	function command.allow_unknown_hook_name() return made({ "--allow-unknown-hook-name" }, {}) end
	--: is_function(command.allow_unknown_hook_name, {  }, { OfGitHook })
	function command.to_stdin(value) return made({ "--to-stdin=" .. value.path }, { value }) end
	--: is_function(command.to_stdin, { Place }, { OfGitHook })
	function command.ignore_missing() return made({ "--ignore-missing" }, {}) end
	--: is_function(command.ignore_missing, {  }, { OfGitHook })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitHook })
	function command.show_scope() return made({ "--show-scope" }, {}) end
	--: is_function(command.show_scope, {  }, { OfGitHook })
	function command.jobs_() return made({ "--jobs" }, {}) end
	--: is_function(command.jobs_, {  }, { OfGitHook })
	M.hook = command
end

--: OfGitHookList = { is = "git hook list", words = List(String), places = List(Place) }
--: extends(OfGitHookList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git hook list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitHookList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "hook", "list" }, list)
	 end
	--: is_function(command.call, { List(OfGitHookList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitHookList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitHookList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitHookList })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitHookList })
	function command.show_scope() return made({ "--show-scope" }, {}) end
	--: is_function(command.show_scope, {  }, { OfGitHookList })
	M.hook_list = command
end

--: OfGitHttpBackend = { is = "git http-backend", words = List(String), places = List(Place) }
--: extends(OfGitHttpBackend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git http-backend", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitHttpBackend })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "http-backend" }, list)
	 end
	--: is_function(command.call, { List(OfGitHttpBackend) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitHttpBackend })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitHttpBackend })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitHttpBackend })
	M.http_backend = command
end

--: OfGitHttpBackendHttpBackend = { is = "git http-backend http-backend", words = List(String), places = List(Place) }
--: extends(OfGitHttpBackendHttpBackend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git http-backend http-backend", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitHttpBackendHttpBackend })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "http-backend", "http-backend" }, list)
	 end
	--: is_function(command.call, { List(OfGitHttpBackendHttpBackend) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitHttpBackendHttpBackend })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitHttpBackendHttpBackend })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitHttpBackendHttpBackend })
	M.http_backend_http_backend = command
end

--: OfGitHttpFetch = { is = "git http-fetch", words = List(String), places = List(Place) }
--: extends(OfGitHttpFetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git http-fetch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitHttpFetch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "http-fetch" }, list)
	 end
	--: is_function(command.call, { List(OfGitHttpFetch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitHttpFetch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitHttpFetch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitHttpFetch })
	function command.c() return made({ "-c" }, {}) end
	--: is_function(command.c, {  }, { OfGitHttpFetch })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfGitHttpFetch })
	function command.d() return made({ "-d" }, {}) end
	--: is_function(command.d, {  }, { OfGitHttpFetch })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGitHttpFetch })
	function command.c_() return made({ "-c" }, {}) end
	--: is_function(command.c_, {  }, { OfGitHttpFetch })
	function command.t_() return made({ "-t" }, {}) end
	--: is_function(command.t_, {  }, { OfGitHttpFetch })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfGitHttpFetch })
	function command.w(value) return made({ "-w", value.path }, { value }) end
	--: is_function(command.w, { Place }, { OfGitHttpFetch })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitHttpFetch })
	function command.packfile(value) return made({ "--packfile=" .. words.text(value) }, {  }) end
	--: is_function(command.packfile, { String }, { OfGitHttpFetch })
	function command.index_pack_arg(value) return made({ "--index-pack-arg=" .. words.text(value) }, {  }) end
	--: is_function(command.index_pack_arg, { String }, { OfGitHttpFetch })
	function command.recover() return made({ "--recover" }, {}) end
	--: is_function(command.recover, {  }, { OfGitHttpFetch })
	M.http_fetch = command
end

--: OfGitHttpPush = { is = "git http-push", words = List(String), places = List(Place) }
--: extends(OfGitHttpPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git http-push", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitHttpPush })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "http-push" }, list)
	 end
	--: is_function(command.call, { List(OfGitHttpPush) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitHttpPush })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitHttpPush })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitHttpPush })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitHttpPush })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitHttpPush })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitHttpPush })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitHttpPush })
	function command.d() return made({ "-d" }, {}) end
	--: is_function(command.d, {  }, { OfGitHttpPush })
	function command.D() return made({ "-D" }, {}) end
	--: is_function(command.D, {  }, { OfGitHttpPush })
	M.http_push = command
end

--: OfGitImapSend = { is = "git imap-send", words = List(String), places = List(Place) }
--: extends(OfGitImapSend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git imap-send", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitImapSend })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "imap-send" }, list)
	 end
	--: is_function(command.call, { List(OfGitImapSend) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitImapSend })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitImapSend })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitImapSend })
	function command.folder() return made({ "--folder" }, {}) end
	--: is_function(command.folder, {  }, { OfGitImapSend })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitImapSend })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitImapSend })
	function command.folder_(value) return made({ "--folder=" .. value.path }, { value }) end
	--: is_function(command.folder_, { Place }, { OfGitImapSend })
	function command.curl() return made({ "--curl" }, {}) end
	--: is_function(command.curl, {  }, { OfGitImapSend })
	function command.no_curl() return made({ "--no-curl" }, {}) end
	--: is_function(command.no_curl, {  }, { OfGitImapSend })
	function command.draft() return made({ "--draft" }, {}) end
	--: is_function(command.draft, {  }, { OfGitImapSend })
	function command.no_draft() return made({ "--no-draft" }, {}) end
	--: is_function(command.no_draft, {  }, { OfGitImapSend })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfGitImapSend })
	M.imap_send = command
end

--: OfGitIndexPack = { is = "git index-pack", words = List(String), places = List(Place) }
--: extends(OfGitIndexPack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git index-pack", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitIndexPack })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "index-pack" }, list)
	 end
	--: is_function(command.call, { List(OfGitIndexPack) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitIndexPack })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitIndexPack })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitIndexPack })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfGitIndexPack })
	function command.o(value) return made({ "-o", value.path }, { value }) end
	--: is_function(command.o, { Place }, { OfGitIndexPack })
	function command.rev_index() return made({ "--rev-index" }, {}) end
	--: is_function(command.rev_index, {  }, { OfGitIndexPack })
	function command.no_rev_index() return made({ "--no-rev-index" }, {}) end
	--: is_function(command.no_rev_index, {  }, { OfGitIndexPack })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitIndexPack })
	function command.fix_thin() return made({ "--fix-thin" }, {}) end
	--: is_function(command.fix_thin, {  }, { OfGitIndexPack })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfGitIndexPack })
	function command.index_version(value) return made({ "--index-version=" .. words.text(value) }, {  }) end
	--: is_function(command.index_version, { String }, { OfGitIndexPack })
	function command.strict(value) if value then return made({ "--strict=" .. words.text(value) }, {  }) end return made({ "--strict" }, {}) end
	--: is_function(command.strict, { Optional(String) }, { OfGitIndexPack })
	function command.progress_title() return made({ "--progress-title" }, {}) end
	--: is_function(command.progress_title, {  }, { OfGitIndexPack })
	function command.check_self_contained_and_connected() return made({ "--check-self-contained-and-connected" }, {}) end
	--: is_function(command.check_self_contained_and_connected, {  }, { OfGitIndexPack })
	function command.fsck_objects(value) if value then return made({ "--fsck-objects=" .. words.text(value) }, {  }) end return made({ "--fsck-objects" }, {}) end
	--: is_function(command.fsck_objects, { Optional(String) }, { OfGitIndexPack })
	function command.threads(value) return made({ "--threads=" .. words.number(value) }, {  }) end
	--: is_function(command.threads, { Number }, { OfGitIndexPack })
	function command.max_input_size(value) return made({ "--max-input-size=" .. words.text(value) }, {  }) end
	--: is_function(command.max_input_size, { String }, { OfGitIndexPack })
	function command.object_format(value) return made({ "--object-format=" .. words.text(value) }, {  }) end
	--: is_function(command.object_format, { String }, { OfGitIndexPack })
	function command.promisor(value) if value then return made({ "--promisor=" .. words.text(value) }, {  }) end return made({ "--promisor" }, {}) end
	--: is_function(command.promisor, { Optional(String) }, { OfGitIndexPack })
	M.index_pack = command
end

--: OfGitInit = { is = "git init", words = List(String), places = List(Place) }
--: extends(OfGitInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git init", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitInit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "init" }, list)
	 end
	--: is_function(command.call, { List(OfGitInit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitInit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitInit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitInit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitInit })
	function command.quiet_() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet_, {  }, { OfGitInit })
	function command.bare() return made({ "--bare" }, {}) end
	--: is_function(command.bare, {  }, { OfGitInit })
	function command.object_format(value) return made({ "--object-format=" .. words.text(value) }, {  }) end
	--: is_function(command.object_format, { String }, { OfGitInit })
	function command.ref_format(value) return made({ "--ref-format=" .. words.text(value) }, {  }) end
	--: is_function(command.ref_format, { String }, { OfGitInit })
	function command.template(value) return made({ "--template=" .. value.path }, { value }) end
	--: is_function(command.template, { Place }, { OfGitInit })
	function command.separate_git_dir(value) return made({ "--separate-git-dir=" .. value.path }, { value }) end
	--: is_function(command.separate_git_dir, { Place }, { OfGitInit })
	function command.initial_branch(value) return made({ "--initial-branch=" .. words.text(value) }, {  }) end
	--: is_function(command.initial_branch, { String }, { OfGitInit })
	function command.shared(value) if value then return made({ "--shared=" .. words.text(value) }, {  }) end return made({ "--shared" }, {}) end
	--: is_function(command.shared, { Optional(String) }, { OfGitInit })
	M.init = command
end

--: OfGitInitDb = { is = "git init-db", words = List(String), places = List(Place) }
--: extends(OfGitInitDb, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git init-db", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitInitDb })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "init-db" }, list)
	 end
	--: is_function(command.call, { List(OfGitInitDb) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitInitDb })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitInitDb })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitInitDb })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGitInitDb })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitInitDb })
	function command.bare() return made({ "--bare" }, {}) end
	--: is_function(command.bare, {  }, { OfGitInitDb })
	function command.template(value) return made({ "--template=" .. value.path }, { value }) end
	--: is_function(command.template, { Place }, { OfGitInitDb })
	function command.separate_git_dir(value) return made({ "--separate-git-dir", value.path }, { value }) end
	--: is_function(command.separate_git_dir, { Place }, { OfGitInitDb })
	function command.shared(value) if value then return made({ "--shared=" .. words.text(value) }, {  }) end return made({ "--shared" }, {}) end
	--: is_function(command.shared, { Optional(String) }, { OfGitInitDb })
	M.init_db = command
end

--: OfGitInstaweb = { is = "git instaweb", words = List(String), places = List(Place) }
--: extends(OfGitInstaweb, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git instaweb", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitInstaweb })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "instaweb" }, list)
	 end
	--: is_function(command.call, { List(OfGitInstaweb) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitInstaweb })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitInstaweb })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitInstaweb })
	function command.local_() return made({ "--local" }, {}) end
	--: is_function(command.local_, {  }, { OfGitInstaweb })
	function command.httpd(value) return made({ "--httpd=" .. words.text(value) }, {  }) end
	--: is_function(command.httpd, { String }, { OfGitInstaweb })
	function command.port(value) return made({ "--port=" .. words.text(value) }, {  }) end
	--: is_function(command.port, { String }, { OfGitInstaweb })
	function command.start() return made({ "--start" }, {}) end
	--: is_function(command.start, {  }, { OfGitInstaweb })
	function command.stop() return made({ "--stop" }, {}) end
	--: is_function(command.stop, {  }, { OfGitInstaweb })
	function command.restart() return made({ "--restart" }, {}) end
	--: is_function(command.restart, {  }, { OfGitInstaweb })
	function command.local__() return made({ "--local" }, {}) end
	--: is_function(command.local__, {  }, { OfGitInstaweb })
	function command.httpd_() return made({ "--httpd" }, {}) end
	--: is_function(command.httpd_, {  }, { OfGitInstaweb })
	function command.module_path() return made({ "--module-path" }, {}) end
	--: is_function(command.module_path, {  }, { OfGitInstaweb })
	function command.port_() return made({ "--port" }, {}) end
	--: is_function(command.port_, {  }, { OfGitInstaweb })
	function command.browser() return made({ "--browser" }, {}) end
	--: is_function(command.browser, {  }, { OfGitInstaweb })
	M.instaweb = command
end

--: OfGitInterpretTrailers = { is = "git interpret-trailers", words = List(String), places = List(Place) }
--: extends(OfGitInterpretTrailers, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git interpret-trailers", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitInterpretTrailers })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "interpret-trailers" }, list)
	 end
	--: is_function(command.call, { List(OfGitInterpretTrailers) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitInterpretTrailers })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitInterpretTrailers })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitInterpretTrailers })
	function command.in_place() return made({ "--in-place" }, {}) end
	--: is_function(command.in_place, {  }, { OfGitInterpretTrailers })
	function command.no_in_place() return made({ "--no-in-place" }, {}) end
	--: is_function(command.no_in_place, {  }, { OfGitInterpretTrailers })
	function command.trim_empty() return made({ "--trim-empty" }, {}) end
	--: is_function(command.trim_empty, {  }, { OfGitInterpretTrailers })
	function command.no_trim_empty() return made({ "--no-trim-empty" }, {}) end
	--: is_function(command.no_trim_empty, {  }, { OfGitInterpretTrailers })
	function command.trailer(value) return made({ "--trailer=" .. words.text(value) }, {  }) end
	--: is_function(command.trailer, { String }, { OfGitInterpretTrailers })
	function command.no_trailer() return made({ "--no-trailer" }, {}) end
	--: is_function(command.no_trailer, {  }, { OfGitInterpretTrailers })
	function command.where(value) return made({ "--where=" .. words.text(value) }, {  }) end
	--: is_function(command.where, { String }, { OfGitInterpretTrailers })
	function command.no_where() return made({ "--no-where" }, {}) end
	--: is_function(command.no_where, {  }, { OfGitInterpretTrailers })
	function command.if_exists(value) return made({ "--if-exists=" .. words.text(value) }, {  }) end
	--: is_function(command.if_exists, { String }, { OfGitInterpretTrailers })
	function command.no_if_exists() return made({ "--no-if-exists" }, {}) end
	--: is_function(command.no_if_exists, {  }, { OfGitInterpretTrailers })
	function command.if_missing(value) return made({ "--if-missing=" .. words.text(value) }, {  }) end
	--: is_function(command.if_missing, { String }, { OfGitInterpretTrailers })
	function command.no_if_missing() return made({ "--no-if-missing" }, {}) end
	--: is_function(command.no_if_missing, {  }, { OfGitInterpretTrailers })
	function command.only_trailers() return made({ "--only-trailers" }, {}) end
	--: is_function(command.only_trailers, {  }, { OfGitInterpretTrailers })
	function command.no_only_trailers() return made({ "--no-only-trailers" }, {}) end
	--: is_function(command.no_only_trailers, {  }, { OfGitInterpretTrailers })
	function command.only_input() return made({ "--only-input" }, {}) end
	--: is_function(command.only_input, {  }, { OfGitInterpretTrailers })
	function command.no_only_input() return made({ "--no-only-input" }, {}) end
	--: is_function(command.no_only_input, {  }, { OfGitInterpretTrailers })
	function command.unfold() return made({ "--unfold" }, {}) end
	--: is_function(command.unfold, {  }, { OfGitInterpretTrailers })
	function command.no_unfold() return made({ "--no-unfold" }, {}) end
	--: is_function(command.no_unfold, {  }, { OfGitInterpretTrailers })
	function command.parse() return made({ "--parse" }, {}) end
	--: is_function(command.parse, {  }, { OfGitInterpretTrailers })
	function command.divider() return made({ "--divider" }, {}) end
	--: is_function(command.divider, {  }, { OfGitInterpretTrailers })
	function command.no_divider() return made({ "--no-divider" }, {}) end
	--: is_function(command.no_divider, {  }, { OfGitInterpretTrailers })
	M.interpret_trailers = command
end

--: OfGitLastModified = { is = "git last-modified", words = List(String), places = List(Place) }
--: extends(OfGitLastModified, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git last-modified", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitLastModified })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "last-modified" }, list)
	 end
	--: is_function(command.call, { List(OfGitLastModified) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitLastModified })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitLastModified })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitLastModified })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfGitLastModified })
	function command.show_trees() return made({ "--show-trees" }, {}) end
	--: is_function(command.show_trees, {  }, { OfGitLastModified })
	function command.recursive_() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive_, {  }, { OfGitLastModified })
	function command.show_trees_() return made({ "--show-trees" }, {}) end
	--: is_function(command.show_trees_, {  }, { OfGitLastModified })
	function command.max_depth(value) return made({ "--max-depth=" .. words.text(value) }, {  }) end
	--: is_function(command.max_depth, { String }, { OfGitLastModified })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitLastModified })
	M.last_modified = command
end

--: OfGitLog = { is = "git log", words = List(String), places = List(Place) }
--: extends(OfGitLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git log", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitLog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "log" }, list)
	 end
	--: is_function(command.call, { List(OfGitLog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitLog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitLog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitLog })
	function command.follow() return made({ "--follow" }, {}) end
	--: is_function(command.follow, {  }, { OfGitLog })
	function command.no_decorate() return made({ "--no-decorate" }, {}) end
	--: is_function(command.no_decorate, {  }, { OfGitLog })
	function command.decorate(value) if value then return made({ "--decorate=" .. value }, {  }) end return made({ "--decorate" }, {}) end
	--: is_function(command.decorate, { Optional(OneOf("short", "full", "auto", "no")) }, { OfGitLog })
	function command.decorate_refs(value) return made({ "--decorate-refs=" .. words.text(value) }, {  }) end
	--: is_function(command.decorate_refs, { String }, { OfGitLog })
	function command.decorate_refs_exclude(value) return made({ "--decorate-refs-exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.decorate_refs_exclude, { String }, { OfGitLog })
	function command.clear_decorations() return made({ "--clear-decorations" }, {}) end
	--: is_function(command.clear_decorations, {  }, { OfGitLog })
	function command.source() return made({ "--source" }, {}) end
	--: is_function(command.source, {  }, { OfGitLog })
	function command.mailmap() return made({ "--mailmap" }, {}) end
	--: is_function(command.mailmap, {  }, { OfGitLog })
	function command.no_mailmap() return made({ "--no-mailmap" }, {}) end
	--: is_function(command.no_mailmap, {  }, { OfGitLog })
	function command.use_mailmap() return made({ "--use-mailmap" }, {}) end
	--: is_function(command.use_mailmap, {  }, { OfGitLog })
	function command.no_use_mailmap() return made({ "--no-use-mailmap" }, {}) end
	--: is_function(command.no_use_mailmap, {  }, { OfGitLog })
	function command.full_diff() return made({ "--full-diff" }, {}) end
	--: is_function(command.full_diff, {  }, { OfGitLog })
	function command.log_size() return made({ "--log-size" }, {}) end
	--: is_function(command.log_size, {  }, { OfGitLog })
	function command.L(value) return made({ "-L" .. words.text(value) }, {  }) end
	--: is_function(command.L, { String }, { OfGitLog })
	function command.L_(value) return made({ "-L" .. words.text(value) }, {  }) end
	--: is_function(command.L_, { String }, { OfGitLog })
	function command.max_count(value) return made({ "--max-count=" .. words.number(value) }, {  }) end
	--: is_function(command.max_count, { Number }, { OfGitLog })
	function command.max_count_oldest(value) return made({ "--max-count-oldest=" .. words.number(value) }, {  }) end
	--: is_function(command.max_count_oldest, { Number }, { OfGitLog })
	function command.skip(value) return made({ "--skip=" .. words.number(value) }, {  }) end
	--: is_function(command.skip, { Number }, { OfGitLog })
	function command.since(value) return made({ "--since=" .. words.text(value) }, {  }) end
	--: is_function(command.since, { String }, { OfGitLog })
	function command.after(value) return made({ "--after=" .. words.text(value) }, {  }) end
	--: is_function(command.after, { String }, { OfGitLog })
	function command.since_as_filter(value) return made({ "--since-as-filter=" .. words.text(value) }, {  }) end
	--: is_function(command.since_as_filter, { String }, { OfGitLog })
	function command.until_(value) return made({ "--until=" .. words.text(value) }, {  }) end
	--: is_function(command.until_, { String }, { OfGitLog })
	function command.before(value) return made({ "--before=" .. words.text(value) }, {  }) end
	--: is_function(command.before, { String }, { OfGitLog })
	function command.author(value) return made({ "--author=" .. words.text(value) }, {  }) end
	--: is_function(command.author, { String }, { OfGitLog })
	function command.committer(value) return made({ "--committer=" .. words.text(value) }, {  }) end
	--: is_function(command.committer, { String }, { OfGitLog })
	function command.grep_reflog(value) return made({ "--grep-reflog=" .. words.text(value) }, {  }) end
	--: is_function(command.grep_reflog, { String }, { OfGitLog })
	function command.grep(value) return made({ "--grep=" .. words.text(value) }, {  }) end
	--: is_function(command.grep, { String }, { OfGitLog })
	function command.all_match() return made({ "--all-match" }, {}) end
	--: is_function(command.all_match, {  }, { OfGitLog })
	function command.invert_grep() return made({ "--invert-grep" }, {}) end
	--: is_function(command.invert_grep, {  }, { OfGitLog })
	function command.regexp_ignore_case() return made({ "--regexp-ignore-case" }, {}) end
	--: is_function(command.regexp_ignore_case, {  }, { OfGitLog })
	function command.basic_regexp() return made({ "--basic-regexp" }, {}) end
	--: is_function(command.basic_regexp, {  }, { OfGitLog })
	function command.extended_regexp() return made({ "--extended-regexp" }, {}) end
	--: is_function(command.extended_regexp, {  }, { OfGitLog })
	function command.fixed_strings() return made({ "--fixed-strings" }, {}) end
	--: is_function(command.fixed_strings, {  }, { OfGitLog })
	function command.perl_regexp() return made({ "--perl-regexp" }, {}) end
	--: is_function(command.perl_regexp, {  }, { OfGitLog })
	function command.remove_empty() return made({ "--remove-empty" }, {}) end
	--: is_function(command.remove_empty, {  }, { OfGitLog })
	function command.merges() return made({ "--merges" }, {}) end
	--: is_function(command.merges, {  }, { OfGitLog })
	function command.no_merges() return made({ "--no-merges" }, {}) end
	--: is_function(command.no_merges, {  }, { OfGitLog })
	function command.min_parents(value) return made({ "--min-parents=" .. words.number(value) }, {  }) end
	--: is_function(command.min_parents, { Number }, { OfGitLog })
	function command.max_parents(value) return made({ "--max-parents=" .. words.number(value) }, {  }) end
	--: is_function(command.max_parents, { Number }, { OfGitLog })
	function command.no_min_parents() return made({ "--no-min-parents" }, {}) end
	--: is_function(command.no_min_parents, {  }, { OfGitLog })
	function command.no_max_parents() return made({ "--no-max-parents" }, {}) end
	--: is_function(command.no_max_parents, {  }, { OfGitLog })
	function command.first_parent() return made({ "--first-parent" }, {}) end
	--: is_function(command.first_parent, {  }, { OfGitLog })
	function command.exclude_first_parent_only() return made({ "--exclude-first-parent-only" }, {}) end
	--: is_function(command.exclude_first_parent_only, {  }, { OfGitLog })
	function command.maximal_only() return made({ "--maximal-only" }, {}) end
	--: is_function(command.maximal_only, {  }, { OfGitLog })
	function command.not_() return made({ "--not" }, {}) end
	--: is_function(command.not_, {  }, { OfGitLog })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitLog })
	function command.branches(value) if value then return made({ "--branches=" .. words.text(value) }, {  }) end return made({ "--branches" }, {}) end
	--: is_function(command.branches, { Optional(String) }, { OfGitLog })
	function command.tags(value) if value then return made({ "--tags=" .. words.text(value) }, {  }) end return made({ "--tags" }, {}) end
	--: is_function(command.tags, { Optional(String) }, { OfGitLog })
	function command.remotes(value) if value then return made({ "--remotes=" .. words.text(value) }, {  }) end return made({ "--remotes" }, {}) end
	--: is_function(command.remotes, { Optional(String) }, { OfGitLog })
	function command.glob(value) return made({ "--glob=" .. words.text(value) }, {  }) end
	--: is_function(command.glob, { String }, { OfGitLog })
	function command.exclude(value) return made({ "--exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfGitLog })
	function command.exclude_hidden(value) return made({ "--exclude-hidden=" .. value }, {  }) end
	--: is_function(command.exclude_hidden, { OneOf("fetch", "receive", "uploadpack") }, { OfGitLog })
	function command.reflog() return made({ "--reflog" }, {}) end
	--: is_function(command.reflog, {  }, { OfGitLog })
	function command.alternate_refs() return made({ "--alternate-refs" }, {}) end
	--: is_function(command.alternate_refs, {  }, { OfGitLog })
	function command.single_worktree() return made({ "--single-worktree" }, {}) end
	--: is_function(command.single_worktree, {  }, { OfGitLog })
	function command.ignore_missing() return made({ "--ignore-missing" }, {}) end
	--: is_function(command.ignore_missing, {  }, { OfGitLog })
	function command.bisect() return made({ "--bisect" }, {}) end
	--: is_function(command.bisect, {  }, { OfGitLog })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitLog })
	function command.cherry_mark() return made({ "--cherry-mark" }, {}) end
	--: is_function(command.cherry_mark, {  }, { OfGitLog })
	function command.cherry_pick() return made({ "--cherry-pick" }, {}) end
	--: is_function(command.cherry_pick, {  }, { OfGitLog })
	function command.left_only() return made({ "--left-only" }, {}) end
	--: is_function(command.left_only, {  }, { OfGitLog })
	function command.right_only() return made({ "--right-only" }, {}) end
	--: is_function(command.right_only, {  }, { OfGitLog })
	function command.cherry() return made({ "--cherry" }, {}) end
	--: is_function(command.cherry, {  }, { OfGitLog })
	function command.walk_reflogs() return made({ "--walk-reflogs" }, {}) end
	--: is_function(command.walk_reflogs, {  }, { OfGitLog })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfGitLog })
	function command.boundary() return made({ "--boundary" }, {}) end
	--: is_function(command.boundary, {  }, { OfGitLog })
	function command.simplify_by_decoration() return made({ "--simplify-by-decoration" }, {}) end
	--: is_function(command.simplify_by_decoration, {  }, { OfGitLog })
	function command.show_pulls() return made({ "--show-pulls" }, {}) end
	--: is_function(command.show_pulls, {  }, { OfGitLog })
	function command.full_history() return made({ "--full-history" }, {}) end
	--: is_function(command.full_history, {  }, { OfGitLog })
	function command.dense() return made({ "--dense" }, {}) end
	--: is_function(command.dense, {  }, { OfGitLog })
	function command.sparse() return made({ "--sparse" }, {}) end
	--: is_function(command.sparse, {  }, { OfGitLog })
	function command.simplify_merges() return made({ "--simplify-merges" }, {}) end
	--: is_function(command.simplify_merges, {  }, { OfGitLog })
	function command.ancestry_path(value) if value then return made({ "--ancestry-path=" .. words.text(value) }, {  }) end return made({ "--ancestry-path" }, {}) end
	--: is_function(command.ancestry_path, { Optional(String) }, { OfGitLog })
	function command.date_order() return made({ "--date-order" }, {}) end
	--: is_function(command.date_order, {  }, { OfGitLog })
	function command.author_date_order() return made({ "--author-date-order" }, {}) end
	--: is_function(command.author_date_order, {  }, { OfGitLog })
	function command.topo_order() return made({ "--topo-order" }, {}) end
	--: is_function(command.topo_order, {  }, { OfGitLog })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfGitLog })
	function command.no_walk(value) if value then return made({ "--no-walk=" .. value }, {  }) end return made({ "--no-walk" }, {}) end
	--: is_function(command.no_walk, { Optional(OneOf("sorted", "unsorted")) }, { OfGitLog })
	function command.do_walk() return made({ "--do-walk" }, {}) end
	--: is_function(command.do_walk, {  }, { OfGitLog })
	function command.pretty(value) if value then return made({ "--pretty=" .. words.text(value) }, {  }) end return made({ "--pretty" }, {}) end
	--: is_function(command.pretty, { Optional(String) }, { OfGitLog })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfGitLog })
	function command.abbrev_commit() return made({ "--abbrev-commit" }, {}) end
	--: is_function(command.abbrev_commit, {  }, { OfGitLog })
	function command.no_abbrev_commit() return made({ "--no-abbrev-commit" }, {}) end
	--: is_function(command.no_abbrev_commit, {  }, { OfGitLog })
	function command.oneline() return made({ "--oneline" }, {}) end
	--: is_function(command.oneline, {  }, { OfGitLog })
	function command.encoding(value) return made({ "--encoding=" .. words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfGitLog })
	function command.expand_tabs(value) return made({ "--expand-tabs=" .. words.number(value) }, {  }) end
	--: is_function(command.expand_tabs, { Number }, { OfGitLog })
	function command.expand_tabs_() return made({ "--expand-tabs" }, {}) end
	--: is_function(command.expand_tabs_, {  }, { OfGitLog })
	function command.no_expand_tabs() return made({ "--no-expand-tabs" }, {}) end
	--: is_function(command.no_expand_tabs, {  }, { OfGitLog })
	function command.notes(value) if value then return made({ "--notes=" .. words.text(value) }, {  }) end return made({ "--notes" }, {}) end
	--: is_function(command.notes, { Optional(String) }, { OfGitLog })
	function command.no_notes() return made({ "--no-notes" }, {}) end
	--: is_function(command.no_notes, {  }, { OfGitLog })
	function command.show_notes_by_default() return made({ "--show-notes-by-default" }, {}) end
	--: is_function(command.show_notes_by_default, {  }, { OfGitLog })
	function command.show_notes(value) if value then return made({ "--show-notes=" .. words.text(value) }, {  }) end return made({ "--show-notes" }, {}) end
	--: is_function(command.show_notes, { Optional(String) }, { OfGitLog })
	function command.standard_notes() return made({ "--standard-notes" }, {}) end
	--: is_function(command.standard_notes, {  }, { OfGitLog })
	function command.no_standard_notes() return made({ "--no-standard-notes" }, {}) end
	--: is_function(command.no_standard_notes, {  }, { OfGitLog })
	function command.show_signature() return made({ "--show-signature" }, {}) end
	--: is_function(command.show_signature, {  }, { OfGitLog })
	function command.relative_date() return made({ "--relative-date" }, {}) end
	--: is_function(command.relative_date, {  }, { OfGitLog })
	function command.date(value) return made({ "--date=" .. words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfGitLog })
	function command.parents() return made({ "--parents" }, {}) end
	--: is_function(command.parents, {  }, { OfGitLog })
	function command.children() return made({ "--children" }, {}) end
	--: is_function(command.children, {  }, { OfGitLog })
	function command.left_right() return made({ "--left-right" }, {}) end
	--: is_function(command.left_right, {  }, { OfGitLog })
	function command.graph() return made({ "--graph" }, {}) end
	--: is_function(command.graph, {  }, { OfGitLog })
	function command.show_linear_break(value) if value then return made({ "--show-linear-break=" .. words.text(value) }, {  }) end return made({ "--show-linear-break" }, {}) end
	--: is_function(command.show_linear_break, { Optional(String) }, { OfGitLog })
	function command.graph_lane_limit(value) return made({ "--graph-lane-limit=" .. words.number(value) }, {  }) end
	--: is_function(command.graph_lane_limit, { Number }, { OfGitLog })
	function command.no_graph_indent() return made({ "--no-graph-indent" }, {}) end
	--: is_function(command.no_graph_indent, {  }, { OfGitLog })
	function command.graph_indent() return made({ "--graph-indent" }, {}) end
	--: is_function(command.graph_indent, {  }, { OfGitLog })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitLog })
	function command.no_patch() return made({ "--no-patch" }, {}) end
	--: is_function(command.no_patch, {  }, { OfGitLog })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfGitLog })
	function command.c() return made({ "-c" }, {}) end
	--: is_function(command.c, {  }, { OfGitLog })
	function command.cc() return made({ "--cc" }, {}) end
	--: is_function(command.cc, {  }, { OfGitLog })
	function command.dd() return made({ "--dd" }, {}) end
	--: is_function(command.dd, {  }, { OfGitLog })
	function command.remerge_diff() return made({ "--remerge-diff" }, {}) end
	--: is_function(command.remerge_diff, {  }, { OfGitLog })
	function command.no_diff_merges() return made({ "--no-diff-merges" }, {}) end
	--: is_function(command.no_diff_merges, {  }, { OfGitLog })
	function command.diff_merges(value) return made({ "--diff-merges=" .. words.text(value) }, {  }) end
	--: is_function(command.diff_merges, { String }, { OfGitLog })
	function command.combined_all_paths() return made({ "--combined-all-paths" }, {}) end
	--: is_function(command.combined_all_paths, {  }, { OfGitLog })
	function command.unified(value) return made({ "--unified=" .. words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfGitLog })
	function command.output(value) return made({ "--output=" .. value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfGitLog })
	function command.output_indicator_new(value) return made({ "--output-indicator-new=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_new, { String }, { OfGitLog })
	function command.output_indicator_old(value) return made({ "--output-indicator-old=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_old, { String }, { OfGitLog })
	function command.output_indicator_context(value) return made({ "--output-indicator-context=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_context, { String }, { OfGitLog })
	function command.raw_() return made({ "--raw" }, {}) end
	--: is_function(command.raw_, {  }, { OfGitLog })
	function command.patch_with_raw() return made({ "--patch-with-raw" }, {}) end
	--: is_function(command.patch_with_raw, {  }, { OfGitLog })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfGitLog })
	function command.indent_heuristic() return made({ "--indent-heuristic" }, {}) end
	--: is_function(command.indent_heuristic, {  }, { OfGitLog })
	function command.no_indent_heuristic() return made({ "--no-indent-heuristic" }, {}) end
	--: is_function(command.no_indent_heuristic, {  }, { OfGitLog })
	function command.minimal() return made({ "--minimal" }, {}) end
	--: is_function(command.minimal, {  }, { OfGitLog })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfGitLog })
	function command.histogram() return made({ "--histogram" }, {}) end
	--: is_function(command.histogram, {  }, { OfGitLog })
	function command.anchored(value) return made({ "--anchored=" .. words.text(value) }, {  }) end
	--: is_function(command.anchored, { String }, { OfGitLog })
	function command.diff_algorithm(value) return made({ "--diff-algorithm=" .. value }, {  }) end
	--: is_function(command.diff_algorithm, { OneOf("patience", "minimal", "histogram", "myers") }, { OfGitLog })
	function command.stat(value) if value then return made({ "--stat=" .. words.text(value) }, {  }) end return made({ "--stat" }, {}) end
	--: is_function(command.stat, { Optional(String) }, { OfGitLog })
	function command.compact_summary() return made({ "--compact-summary" }, {}) end
	--: is_function(command.compact_summary, {  }, { OfGitLog })
	function command.numstat() return made({ "--numstat" }, {}) end
	--: is_function(command.numstat, {  }, { OfGitLog })
	function command.shortstat() return made({ "--shortstat" }, {}) end
	--: is_function(command.shortstat, {  }, { OfGitLog })
	function command.dirstat(value) if value then return made({ "--dirstat=" .. words.text(value) }, {  }) end return made({ "--dirstat" }, {}) end
	--: is_function(command.dirstat, { Optional(String) }, { OfGitLog })
	function command.cumulative() return made({ "--cumulative" }, {}) end
	--: is_function(command.cumulative, {  }, { OfGitLog })
	function command.dirstat_by_file(value) if value then return made({ "--dirstat-by-file=" .. words.text(value) }, {  }) end return made({ "--dirstat-by-file" }, {}) end
	--: is_function(command.dirstat_by_file, { Optional(String) }, { OfGitLog })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfGitLog })
	function command.patch_with_stat() return made({ "--patch-with-stat" }, {}) end
	--: is_function(command.patch_with_stat, {  }, { OfGitLog })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitLog })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfGitLog })
	function command.name_status() return made({ "--name-status" }, {}) end
	--: is_function(command.name_status, {  }, { OfGitLog })
	function command.submodule(value) if value then return made({ "--submodule=" .. words.text(value) }, {  }) end return made({ "--submodule" }, {}) end
	--: is_function(command.submodule, { Optional(String) }, { OfGitLog })
	function command.color(value) if value then return made({ "--color=" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfGitLog })
	function command.no_color() return made({ "--no-color" }, {}) end
	--: is_function(command.no_color, {  }, { OfGitLog })
	function command.color_moved(value) if value then return made({ "--color-moved=" .. words.text(value) }, {  }) end return made({ "--color-moved" }, {}) end
	--: is_function(command.color_moved, { Optional(String) }, { OfGitLog })
	function command.no_color_moved() return made({ "--no-color-moved" }, {}) end
	--: is_function(command.no_color_moved, {  }, { OfGitLog })
	function command.color_moved_ws(value) return made({ "--color-moved-ws=" .. words.text(value) }, {  }) end
	--: is_function(command.color_moved_ws, { String }, { OfGitLog })
	function command.no_color_moved_ws() return made({ "--no-color-moved-ws" }, {}) end
	--: is_function(command.no_color_moved_ws, {  }, { OfGitLog })
	function command.word_diff(value) if value then return made({ "--word-diff=" .. words.text(value) }, {  }) end return made({ "--word-diff" }, {}) end
	--: is_function(command.word_diff, { Optional(String) }, { OfGitLog })
	function command.word_diff_regex(value) return made({ "--word-diff-regex=" .. words.text(value) }, {  }) end
	--: is_function(command.word_diff_regex, { String }, { OfGitLog })
	function command.color_words(value) if value then return made({ "--color-words=" .. words.text(value) }, {  }) end return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, { Optional(String) }, { OfGitLog })
	function command.no_renames() return made({ "--no-renames" }, {}) end
	--: is_function(command.no_renames, {  }, { OfGitLog })
	function command.rename_empty() return made({ "--rename-empty" }, {}) end
	--: is_function(command.rename_empty, {  }, { OfGitLog })
	function command.no_rename_empty() return made({ "--no-rename-empty" }, {}) end
	--: is_function(command.no_rename_empty, {  }, { OfGitLog })
	function command.check() return made({ "--check" }, {}) end
	--: is_function(command.check, {  }, { OfGitLog })
	function command.ws_error_highlight(value) return made({ "--ws-error-highlight=" .. words.text(value) }, {  }) end
	--: is_function(command.ws_error_highlight, { String }, { OfGitLog })
	function command.full_index() return made({ "--full-index" }, {}) end
	--: is_function(command.full_index, {  }, { OfGitLog })
	function command.binary() return made({ "--binary" }, {}) end
	--: is_function(command.binary, {  }, { OfGitLog })
	function command.abbrev(value) if value then return made({ "--abbrev=" .. words.number(value) }, {  }) end return made({ "--abbrev" }, {}) end
	--: is_function(command.abbrev, { Optional(Number) }, { OfGitLog })
	function command.break_rewrites(value) if value then return made({ "--break-rewrites=" .. words.text(value) }, {  }) end return made({ "--break-rewrites" }, {}) end
	--: is_function(command.break_rewrites, { Optional(String) }, { OfGitLog })
	function command.find_renames(value) if value then return made({ "--find-renames=" .. words.number(value) }, {  }) end return made({ "--find-renames" }, {}) end
	--: is_function(command.find_renames, { Optional(Number) }, { OfGitLog })
	function command.find_copies(value) if value then return made({ "--find-copies=" .. words.number(value) }, {  }) end return made({ "--find-copies" }, {}) end
	--: is_function(command.find_copies, { Optional(Number) }, { OfGitLog })
	function command.find_copies_harder() return made({ "--find-copies-harder" }, {}) end
	--: is_function(command.find_copies_harder, {  }, { OfGitLog })
	function command.irreversible_delete() return made({ "--irreversible-delete" }, {}) end
	--: is_function(command.irreversible_delete, {  }, { OfGitLog })
	function command.l(value) return made({ "-l" .. words.number(value) }, {  }) end
	--: is_function(command.l, { Number }, { OfGitLog })
	function command.diff_filter(value) if value then return made({ "--diff-filter=" .. words.text(value) }, {  }) end return made({ "--diff-filter" }, {}) end
	--: is_function(command.diff_filter, { Optional(String) }, { OfGitLog })
	function command.S(value) return made({ "-S" .. words.text(value) }, {  }) end
	--: is_function(command.S, { String }, { OfGitLog })
	function command.G(value) return made({ "-G" .. words.text(value) }, {  }) end
	--: is_function(command.G, { String }, { OfGitLog })
	function command.find_object(value) return made({ "--find-object=" .. words.text(value) }, {  }) end
	--: is_function(command.find_object, { String }, { OfGitLog })
	function command.pickaxe_all() return made({ "--pickaxe-all" }, {}) end
	--: is_function(command.pickaxe_all, {  }, { OfGitLog })
	function command.pickaxe_regex() return made({ "--pickaxe-regex" }, {}) end
	--: is_function(command.pickaxe_regex, {  }, { OfGitLog })
	function command.O(value) return made({ "-O" .. words.text(value) }, {  }) end
	--: is_function(command.O, { String }, { OfGitLog })
	function command.skip_to(value) return made({ "--skip-to=" .. value.path }, { value }) end
	--: is_function(command.skip_to, { Place }, { OfGitLog })
	function command.rotate_to(value) return made({ "--rotate-to=" .. value.path }, { value }) end
	--: is_function(command.rotate_to, { Place }, { OfGitLog })
	function command.R() return made({ "-R" }, {}) end
	--: is_function(command.R, {  }, { OfGitLog })
	function command.relative(value) if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {}) end
	--: is_function(command.relative, { Optional(Place) }, { OfGitLog })
	function command.no_relative() return made({ "--no-relative" }, {}) end
	--: is_function(command.no_relative, {  }, { OfGitLog })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfGitLog })
	function command.ignore_cr_at_eol() return made({ "--ignore-cr-at-eol" }, {}) end
	--: is_function(command.ignore_cr_at_eol, {  }, { OfGitLog })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfGitLog })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfGitLog })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfGitLog })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfGitLog })
	function command.ignore_matching_lines(value) return made({ "--ignore-matching-lines=" .. words.text(value) }, {  }) end
	--: is_function(command.ignore_matching_lines, { String }, { OfGitLog })
	function command.inter_hunk_context(value) return made({ "--inter-hunk-context=" .. words.number(value) }, {  }) end
	--: is_function(command.inter_hunk_context, { Number }, { OfGitLog })
	function command.function_context() return made({ "--function-context" }, {}) end
	--: is_function(command.function_context, {  }, { OfGitLog })
	function command.ext_diff() return made({ "--ext-diff" }, {}) end
	--: is_function(command.ext_diff, {  }, { OfGitLog })
	function command.no_ext_diff() return made({ "--no-ext-diff" }, {}) end
	--: is_function(command.no_ext_diff, {  }, { OfGitLog })
	function command.textconv() return made({ "--textconv" }, {}) end
	--: is_function(command.textconv, {  }, { OfGitLog })
	function command.no_textconv() return made({ "--no-textconv" }, {}) end
	--: is_function(command.no_textconv, {  }, { OfGitLog })
	function command.ignore_submodules(value) if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {}) end
	--: is_function(command.ignore_submodules, { Optional(OneOf("none", "untracked", "dirty", "all")) }, { OfGitLog })
	function command.src_prefix(value) return made({ "--src-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.src_prefix, { String }, { OfGitLog })
	function command.dst_prefix(value) return made({ "--dst-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.dst_prefix, { String }, { OfGitLog })
	function command.no_prefix() return made({ "--no-prefix" }, {}) end
	--: is_function(command.no_prefix, {  }, { OfGitLog })
	function command.default_prefix() return made({ "--default-prefix" }, {}) end
	--: is_function(command.default_prefix, {  }, { OfGitLog })
	function command.line_prefix(value) return made({ "--line-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.line_prefix, { String }, { OfGitLog })
	function command.ita_invisible_in_index() return made({ "--ita-invisible-in-index" }, {}) end
	--: is_function(command.ita_invisible_in_index, {  }, { OfGitLog })
	function command.max_depth(value) return made({ "--max-depth=" .. words.text(value) }, {  }) end
	--: is_function(command.max_depth, { String }, { OfGitLog })
	M.log = command
end

--: OfGitLsFiles = { is = "git ls-files", words = List(String), places = List(Place) }
--: extends(OfGitLsFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git ls-files", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitLsFiles })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "ls-files" }, list)
	 end
	--: is_function(command.call, { List(OfGitLsFiles) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitLsFiles })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitLsFiles })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitLsFiles })
	function command.cached() return made({ "--cached" }, {}) end
	--: is_function(command.cached, {  }, { OfGitLsFiles })
	function command.deleted() return made({ "--deleted" }, {}) end
	--: is_function(command.deleted, {  }, { OfGitLsFiles })
	function command.modified() return made({ "--modified" }, {}) end
	--: is_function(command.modified, {  }, { OfGitLsFiles })
	function command.others() return made({ "--others" }, {}) end
	--: is_function(command.others, {  }, { OfGitLsFiles })
	function command.ignored() return made({ "--ignored" }, {}) end
	--: is_function(command.ignored, {  }, { OfGitLsFiles })
	function command.stage() return made({ "--stage" }, {}) end
	--: is_function(command.stage, {  }, { OfGitLsFiles })
	function command.directory() return made({ "--directory" }, {}) end
	--: is_function(command.directory, {  }, { OfGitLsFiles })
	function command.no_empty_directory() return made({ "--no-empty-directory" }, {}) end
	--: is_function(command.no_empty_directory, {  }, { OfGitLsFiles })
	function command.unmerged() return made({ "--unmerged" }, {}) end
	--: is_function(command.unmerged, {  }, { OfGitLsFiles })
	function command.killed() return made({ "--killed" }, {}) end
	--: is_function(command.killed, {  }, { OfGitLsFiles })
	function command.resolve_undo() return made({ "--resolve-undo" }, {}) end
	--: is_function(command.resolve_undo, {  }, { OfGitLsFiles })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitLsFiles })
	function command.deduplicate() return made({ "--deduplicate" }, {}) end
	--: is_function(command.deduplicate, {  }, { OfGitLsFiles })
	function command.exclude(value) return made({ "--exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfGitLsFiles })
	function command.exclude_from(value) return made({ "--exclude-from=" .. value.path }, { value }) end
	--: is_function(command.exclude_from, { Place }, { OfGitLsFiles })
	function command.exclude_per_directory(value) return made({ "--exclude-per-directory=" .. value.path }, { value }) end
	--: is_function(command.exclude_per_directory, { Place }, { OfGitLsFiles })
	function command.exclude_standard() return made({ "--exclude-standard" }, {}) end
	--: is_function(command.exclude_standard, {  }, { OfGitLsFiles })
	function command.error_unmatch() return made({ "--error-unmatch" }, {}) end
	--: is_function(command.error_unmatch, {  }, { OfGitLsFiles })
	function command.with_tree(value) return made({ "--with-tree=" .. words.text(value) }, {  }) end
	--: is_function(command.with_tree, { String }, { OfGitLsFiles })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfGitLsFiles })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfGitLsFiles })
	function command.f() return made({ "-f" }, {}) end
	--: is_function(command.f, {  }, { OfGitLsFiles })
	function command.full_name() return made({ "--full-name" }, {}) end
	--: is_function(command.full_name, {  }, { OfGitLsFiles })
	function command.recurse_submodules() return made({ "--recurse-submodules" }, {}) end
	--: is_function(command.recurse_submodules, {  }, { OfGitLsFiles })
	function command.abbrev(value) if value then return made({ "--abbrev=" .. words.number(value) }, {  }) end return made({ "--abbrev" }, {}) end
	--: is_function(command.abbrev, { Optional(Number) }, { OfGitLsFiles })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfGitLsFiles })
	function command.eol() return made({ "--eol" }, {}) end
	--: is_function(command.eol, {  }, { OfGitLsFiles })
	function command.sparse() return made({ "--sparse" }, {}) end
	--: is_function(command.sparse, {  }, { OfGitLsFiles })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfGitLsFiles })
	M.ls_files = command
end

--: OfGitLsFilesLsFiles = { is = "git ls-files ls-files", words = List(String), places = List(Place) }
--: extends(OfGitLsFilesLsFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git ls-files ls-files", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitLsFilesLsFiles })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "ls-files", "ls-files" }, list)
	 end
	--: is_function(command.call, { List(OfGitLsFilesLsFiles) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitLsFilesLsFiles })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitLsFilesLsFiles })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitLsFilesLsFiles })
	function command.stage() return made({ "--stage" }, {}) end
	--: is_function(command.stage, {  }, { OfGitLsFilesLsFiles })
	M.ls_files_ls_files = command
end

--: OfGitLsRemote = { is = "git ls-remote", words = List(String), places = List(Place) }
--: extends(OfGitLsRemote, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git ls-remote", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitLsRemote })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "ls-remote" }, list)
	 end
	--: is_function(command.call, { List(OfGitLsRemote) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitLsRemote })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitLsRemote })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitLsRemote })
	function command.branches() return made({ "--branches" }, {}) end
	--: is_function(command.branches, {  }, { OfGitLsRemote })
	function command.tags() return made({ "--tags" }, {}) end
	--: is_function(command.tags, {  }, { OfGitLsRemote })
	function command.branches_() return made({ "--branches" }, {}) end
	--: is_function(command.branches_, {  }, { OfGitLsRemote })
	function command.tags_() return made({ "--tags" }, {}) end
	--: is_function(command.tags_, {  }, { OfGitLsRemote })
	function command.refs() return made({ "--refs" }, {}) end
	--: is_function(command.refs, {  }, { OfGitLsRemote })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitLsRemote })
	function command.upload_pack(value) return made({ "--upload-pack=" .. words.text(value) }, {  }) end
	--: is_function(command.upload_pack, { String }, { OfGitLsRemote })
	function command.exit_code() return made({ "--exit-code" }, {}) end
	--: is_function(command.exit_code, {  }, { OfGitLsRemote })
	function command.get_url() return made({ "--get-url" }, {}) end
	--: is_function(command.get_url, {  }, { OfGitLsRemote })
	function command.symref() return made({ "--symref" }, {}) end
	--: is_function(command.symref, {  }, { OfGitLsRemote })
	function command.sort(value) return made({ "--sort=" .. words.text(value) }, {  }) end
	--: is_function(command.sort, { String }, { OfGitLsRemote })
	function command.server_option(value) return made({ "--server-option=" .. words.text(value) }, {  }) end
	--: is_function(command.server_option, { String }, { OfGitLsRemote })
	M.ls_remote = command
end

--: OfGitLsTree = { is = "git ls-tree", words = List(String), places = List(Place) }
--: extends(OfGitLsTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git ls-tree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitLsTree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "ls-tree" }, list)
	 end
	--: is_function(command.call, { List(OfGitLsTree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitLsTree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitLsTree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitLsTree })
	function command.d() return made({ "-d" }, {}) end
	--: is_function(command.d, {  }, { OfGitLsTree })
	function command.r() return made({ "-r" }, {}) end
	--: is_function(command.r, {  }, { OfGitLsTree })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfGitLsTree })
	function command.long() return made({ "--long" }, {}) end
	--: is_function(command.long, {  }, { OfGitLsTree })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitLsTree })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfGitLsTree })
	function command.name_status() return made({ "--name-status" }, {}) end
	--: is_function(command.name_status, {  }, { OfGitLsTree })
	function command.object_only() return made({ "--object-only" }, {}) end
	--: is_function(command.object_only, {  }, { OfGitLsTree })
	function command.abbrev(value) if value then return made({ "--abbrev=" .. words.number(value) }, {  }) end return made({ "--abbrev" }, {}) end
	--: is_function(command.abbrev, { Optional(Number) }, { OfGitLsTree })
	function command.full_name() return made({ "--full-name" }, {}) end
	--: is_function(command.full_name, {  }, { OfGitLsTree })
	function command.full_tree() return made({ "--full-tree" }, {}) end
	--: is_function(command.full_tree, {  }, { OfGitLsTree })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfGitLsTree })
	M.ls_tree = command
end

--: OfGitMailinfo = { is = "git mailinfo", words = List(String), places = List(Place) }
--: extends(OfGitMailinfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git mailinfo", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitMailinfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "mailinfo" }, list)
	 end
	--: is_function(command.call, { List(OfGitMailinfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitMailinfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitMailinfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitMailinfo })
	function command.k() return made({ "-k" }, {}) end
	--: is_function(command.k, {  }, { OfGitMailinfo })
	function command.b() return made({ "-b" }, {}) end
	--: is_function(command.b, {  }, { OfGitMailinfo })
	function command.u() return made({ "-u" }, {}) end
	--: is_function(command.u, {  }, { OfGitMailinfo })
	function command.encoding(value) return made({ "--encoding=" .. words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfGitMailinfo })
	function command.n() return made({ "-n" }, {}) end
	--: is_function(command.n, {  }, { OfGitMailinfo })
	function command.message_id() return made({ "--message-id" }, {}) end
	--: is_function(command.message_id, {  }, { OfGitMailinfo })
	function command.scissors() return made({ "--scissors" }, {}) end
	--: is_function(command.scissors, {  }, { OfGitMailinfo })
	function command.no_scissors() return made({ "--no-scissors" }, {}) end
	--: is_function(command.no_scissors, {  }, { OfGitMailinfo })
	function command.quoted_cr(value) return made({ "--quoted-cr=" .. words.text(value) }, {  }) end
	--: is_function(command.quoted_cr, { String }, { OfGitMailinfo })
	M.mailinfo = command
end

--: OfGitMailsplit = { is = "git mailsplit", words = List(String), places = List(Place) }
--: extends(OfGitMailsplit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git mailsplit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitMailsplit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "mailsplit" }, list)
	 end
	--: is_function(command.call, { List(OfGitMailsplit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitMailsplit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitMailsplit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitMailsplit })
	function command.o(value) return made({ "-o" .. value.path }, { value }) end
	--: is_function(command.o, { Place }, { OfGitMailsplit })
	function command.b() return made({ "-b" }, {}) end
	--: is_function(command.b, {  }, { OfGitMailsplit })
	function command.d(value) return made({ "-d" .. words.text(value) }, {  }) end
	--: is_function(command.d, { String }, { OfGitMailsplit })
	function command.f(value) return made({ "-f" .. words.text(value) }, {  }) end
	--: is_function(command.f, { String }, { OfGitMailsplit })
	function command.keep_cr() return made({ "--keep-cr" }, {}) end
	--: is_function(command.keep_cr, {  }, { OfGitMailsplit })
	function command.mboxrd() return made({ "--mboxrd" }, {}) end
	--: is_function(command.mboxrd, {  }, { OfGitMailsplit })
	M.mailsplit = command
end

--: OfGitMaintenance = { is = "git maintenance", words = List(String), places = List(Place) }
--: extends(OfGitMaintenance, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git maintenance", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitMaintenance })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "maintenance" }, list)
	 end
	--: is_function(command.call, { List(OfGitMaintenance) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitMaintenance })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitMaintenance })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitMaintenance })
	function command.auto() return made({ "--auto" }, {}) end
	--: is_function(command.auto, {  }, { OfGitMaintenance })
	function command.schedule() return made({ "--schedule" }, {}) end
	--: is_function(command.schedule, {  }, { OfGitMaintenance })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitMaintenance })
	function command.task(value) return made({ "--task=" .. words.text(value) }, {  }) end
	--: is_function(command.task, { String }, { OfGitMaintenance })
	function command.scheduler(value) return made({ "--scheduler=" .. value }, {  }) end
	--: is_function(command.scheduler, { OneOf("auto", "crontab", "systemd-timer", "launchctl", "schtasks") }, { OfGitMaintenance })
	M.maintenance = command
end

--: OfGitMerge = { is = "git merge", words = List(String), places = List(Place) }
--: extends(OfGitMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git merge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitMerge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "merge" }, list)
	 end
	--: is_function(command.call, { List(OfGitMerge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitMerge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitMerge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitMerge })
	function command.n() return made({ "-n" }, {}) end
	--: is_function(command.n, {  }, { OfGitMerge })
	function command.no_commit() return made({ "--no-commit" }, {}) end
	--: is_function(command.no_commit, {  }, { OfGitMerge })
	function command.commit() return made({ "--commit" }, {}) end
	--: is_function(command.commit, {  }, { OfGitMerge })
	function command.no_commit_() return made({ "--no-commit" }, {}) end
	--: is_function(command.no_commit_, {  }, { OfGitMerge })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfGitMerge })
	function command.no_edit() return made({ "--no-edit" }, {}) end
	--: is_function(command.no_edit, {  }, { OfGitMerge })
	function command.cleanup(value) return made({ "--cleanup=" .. words.text(value) }, {  }) end
	--: is_function(command.cleanup, { String }, { OfGitMerge })
	function command.ff() return made({ "--ff" }, {}) end
	--: is_function(command.ff, {  }, { OfGitMerge })
	function command.no_ff() return made({ "--no-ff" }, {}) end
	--: is_function(command.no_ff, {  }, { OfGitMerge })
	function command.ff_only() return made({ "--ff-only" }, {}) end
	--: is_function(command.ff_only, {  }, { OfGitMerge })
	function command.gpg_sign(value) if value then return made({ "--gpg-sign=" .. words.text(value) }, {  }) end return made({ "--gpg-sign" }, {}) end
	--: is_function(command.gpg_sign, { Optional(String) }, { OfGitMerge })
	function command.no_gpg_sign() return made({ "--no-gpg-sign" }, {}) end
	--: is_function(command.no_gpg_sign, {  }, { OfGitMerge })
	function command.log(value) if value then return made({ "--log=" .. words.number(value) }, {  }) end return made({ "--log" }, {}) end
	--: is_function(command.log, { Optional(Number) }, { OfGitMerge })
	function command.no_log() return made({ "--no-log" }, {}) end
	--: is_function(command.no_log, {  }, { OfGitMerge })
	function command.signoff() return made({ "--signoff" }, {}) end
	--: is_function(command.signoff, {  }, { OfGitMerge })
	function command.no_signoff() return made({ "--no-signoff" }, {}) end
	--: is_function(command.no_signoff, {  }, { OfGitMerge })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfGitMerge })
	function command.no_stat() return made({ "--no-stat" }, {}) end
	--: is_function(command.no_stat, {  }, { OfGitMerge })
	function command.compact_summary() return made({ "--compact-summary" }, {}) end
	--: is_function(command.compact_summary, {  }, { OfGitMerge })
	function command.squash() return made({ "--squash" }, {}) end
	--: is_function(command.squash, {  }, { OfGitMerge })
	function command.no_squash() return made({ "--no-squash" }, {}) end
	--: is_function(command.no_squash, {  }, { OfGitMerge })
	function command.verify() return made({ "--verify" }, {}) end
	--: is_function(command.verify, {  }, { OfGitMerge })
	function command.no_verify() return made({ "--no-verify" }, {}) end
	--: is_function(command.no_verify, {  }, { OfGitMerge })
	function command.strategy(value) return made({ "--strategy=" .. words.text(value) }, {  }) end
	--: is_function(command.strategy, { String }, { OfGitMerge })
	function command.strategy_option(value) return made({ "--strategy-option=" .. words.text(value) }, {  }) end
	--: is_function(command.strategy_option, { String }, { OfGitMerge })
	function command.verify_signatures() return made({ "--verify-signatures" }, {}) end
	--: is_function(command.verify_signatures, {  }, { OfGitMerge })
	function command.no_verify_signatures() return made({ "--no-verify-signatures" }, {}) end
	--: is_function(command.no_verify_signatures, {  }, { OfGitMerge })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfGitMerge })
	function command.no_summary() return made({ "--no-summary" }, {}) end
	--: is_function(command.no_summary, {  }, { OfGitMerge })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitMerge })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitMerge })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitMerge })
	function command.no_progress() return made({ "--no-progress" }, {}) end
	--: is_function(command.no_progress, {  }, { OfGitMerge })
	function command.autostash() return made({ "--autostash" }, {}) end
	--: is_function(command.autostash, {  }, { OfGitMerge })
	function command.no_autostash() return made({ "--no-autostash" }, {}) end
	--: is_function(command.no_autostash, {  }, { OfGitMerge })
	function command.allow_unrelated_histories() return made({ "--allow-unrelated-histories" }, {}) end
	--: is_function(command.allow_unrelated_histories, {  }, { OfGitMerge })
	function command.m(value) return made({ "-m", words.text(value) }, {  }) end
	--: is_function(command.m, { String }, { OfGitMerge })
	function command.into_name(value) return made({ "--into-name", words.text(value) }, {  }) end
	--: is_function(command.into_name, { String }, { OfGitMerge })
	function command.file(value) return made({ "--file=" .. value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfGitMerge })
	function command.rerere_autoupdate() return made({ "--rerere-autoupdate" }, {}) end
	--: is_function(command.rerere_autoupdate, {  }, { OfGitMerge })
	function command.no_rerere_autoupdate() return made({ "--no-rerere-autoupdate" }, {}) end
	--: is_function(command.no_rerere_autoupdate, {  }, { OfGitMerge })
	function command.overwrite_ignore() return made({ "--overwrite-ignore" }, {}) end
	--: is_function(command.overwrite_ignore, {  }, { OfGitMerge })
	function command.no_overwrite_ignore() return made({ "--no-overwrite-ignore" }, {}) end
	--: is_function(command.no_overwrite_ignore, {  }, { OfGitMerge })
	function command.abort() return made({ "--abort" }, {}) end
	--: is_function(command.abort, {  }, { OfGitMerge })
	function command.quit() return made({ "--quit" }, {}) end
	--: is_function(command.quit, {  }, { OfGitMerge })
	function command.continue() return made({ "--continue" }, {}) end
	--: is_function(command.continue, {  }, { OfGitMerge })
	M.merge = command
end

--: OfGitMergeBase = { is = "git merge-base", words = List(String), places = List(Place) }
--: extends(OfGitMergeBase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git merge-base", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitMergeBase })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "merge-base" }, list)
	 end
	--: is_function(command.call, { List(OfGitMergeBase) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitMergeBase })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitMergeBase })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitMergeBase })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitMergeBase })
	function command.octopus() return made({ "--octopus" }, {}) end
	--: is_function(command.octopus, {  }, { OfGitMergeBase })
	function command.independent() return made({ "--independent" }, {}) end
	--: is_function(command.independent, {  }, { OfGitMergeBase })
	function command.is_ancestor() return made({ "--is-ancestor" }, {}) end
	--: is_function(command.is_ancestor, {  }, { OfGitMergeBase })
	function command.fork_point() return made({ "--fork-point" }, {}) end
	--: is_function(command.fork_point, {  }, { OfGitMergeBase })
	function command.all_() return made({ "--all" }, {}) end
	--: is_function(command.all_, {  }, { OfGitMergeBase })
	M.merge_base = command
end

--: OfGitMergeFile = { is = "git merge-file", words = List(String), places = List(Place) }
--: extends(OfGitMergeFile, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git merge-file", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitMergeFile })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "merge-file" }, list)
	 end
	--: is_function(command.call, { List(OfGitMergeFile) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitMergeFile })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitMergeFile })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitMergeFile })
	function command.object_id() return made({ "--object-id" }, {}) end
	--: is_function(command.object_id, {  }, { OfGitMergeFile })
	function command.L(value) return made({ "-L", words.text(value) }, {  }) end
	--: is_function(command.L, { String }, { OfGitMergeFile })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfGitMergeFile })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGitMergeFile })
	function command.diff3() return made({ "--diff3" }, {}) end
	--: is_function(command.diff3, {  }, { OfGitMergeFile })
	function command.zdiff3() return made({ "--zdiff3" }, {}) end
	--: is_function(command.zdiff3, {  }, { OfGitMergeFile })
	function command.ours() return made({ "--ours" }, {}) end
	--: is_function(command.ours, {  }, { OfGitMergeFile })
	function command.theirs() return made({ "--theirs" }, {}) end
	--: is_function(command.theirs, {  }, { OfGitMergeFile })
	function command.union() return made({ "--union" }, {}) end
	--: is_function(command.union, {  }, { OfGitMergeFile })
	function command.diff_algorithm(value) return made({ "--diff-algorithm=" .. value }, {  }) end
	--: is_function(command.diff_algorithm, { OneOf("patience", "minimal", "histogram", "myers") }, { OfGitMergeFile })
	M.merge_file = command
end

--: OfGitMergeIndex = { is = "git merge-index", words = List(String), places = List(Place) }
--: extends(OfGitMergeIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git merge-index", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitMergeIndex })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "merge-index" }, list)
	 end
	--: is_function(command.call, { List(OfGitMergeIndex) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitMergeIndex })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitMergeIndex })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitMergeIndex })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGitMergeIndex })
	function command.o() return made({ "-o" }, {}) end
	--: is_function(command.o, {  }, { OfGitMergeIndex })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGitMergeIndex })
	M.merge_index = command
end

--: OfGitMergeOneFile = { is = "git merge-one-file", words = List(String), places = List(Place) }
--: extends(OfGitMergeOneFile, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git merge-one-file", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitMergeOneFile })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "merge-one-file" }, list)
	 end
	--: is_function(command.call, { List(OfGitMergeOneFile) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitMergeOneFile })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitMergeOneFile })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitMergeOneFile })
	M.merge_one_file = command
end

--: OfGitMergeTree = { is = "git merge-tree", words = List(String), places = List(Place) }
--: extends(OfGitMergeTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git merge-tree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitMergeTree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "merge-tree" }, list)
	 end
	--: is_function(command.call, { List(OfGitMergeTree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitMergeTree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitMergeTree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitMergeTree })
	function command.write_tree() return made({ "--write-tree" }, {}) end
	--: is_function(command.write_tree, {  }, { OfGitMergeTree })
	function command.trivial_merge() return made({ "--trivial-merge" }, {}) end
	--: is_function(command.trivial_merge, {  }, { OfGitMergeTree })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitMergeTree })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitMergeTree })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfGitMergeTree })
	function command.messages() return made({ "--messages" }, {}) end
	--: is_function(command.messages, {  }, { OfGitMergeTree })
	function command.no_messages() return made({ "--no-messages" }, {}) end
	--: is_function(command.no_messages, {  }, { OfGitMergeTree })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitMergeTree })
	function command.allow_unrelated_histories() return made({ "--allow-unrelated-histories" }, {}) end
	--: is_function(command.allow_unrelated_histories, {  }, { OfGitMergeTree })
	function command.merge_base(value) return made({ "--merge-base=" .. words.text(value) }, {  }) end
	--: is_function(command.merge_base, { String }, { OfGitMergeTree })
	function command.strategy_option(value) return made({ "--strategy-option=" .. words.text(value) }, {  }) end
	--: is_function(command.strategy_option, { String }, { OfGitMergeTree })
	M.merge_tree = command
end

--: OfGitMergeTreeMergeTree = { is = "git merge-tree merge-tree", words = List(String), places = List(Place) }
--: extends(OfGitMergeTreeMergeTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git merge-tree merge-tree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitMergeTreeMergeTree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "merge-tree", "merge-tree" }, list)
	 end
	--: is_function(command.call, { List(OfGitMergeTreeMergeTree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitMergeTreeMergeTree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitMergeTreeMergeTree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitMergeTreeMergeTree })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitMergeTreeMergeTree })
	M.merge_tree_merge_tree = command
end

--: OfGitMergetool = { is = "git mergetool", words = List(String), places = List(Place) }
--: extends(OfGitMergetool, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git mergetool", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitMergetool })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "mergetool" }, list)
	 end
	--: is_function(command.call, { List(OfGitMergetool) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitMergetool })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitMergetool })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitMergetool })
	function command.tool(value) return made({ "--tool=" .. words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfGitMergetool })
	function command.tool_(value) return made({ "--tool=" .. words.text(value) }, {  }) end
	--: is_function(command.tool_, { String }, { OfGitMergetool })
	function command.tool_help() return made({ "--tool-help" }, {}) end
	--: is_function(command.tool_help, {  }, { OfGitMergetool })
	function command.no_prompt() return made({ "--no-prompt" }, {}) end
	--: is_function(command.no_prompt, {  }, { OfGitMergetool })
	function command.prompt() return made({ "--prompt" }, {}) end
	--: is_function(command.prompt, {  }, { OfGitMergetool })
	function command.gui() return made({ "--gui" }, {}) end
	--: is_function(command.gui, {  }, { OfGitMergetool })
	function command.no_gui() return made({ "--no-gui" }, {}) end
	--: is_function(command.no_gui, {  }, { OfGitMergetool })
	function command.O(value) return made({ "-O" .. words.text(value) }, {  }) end
	--: is_function(command.O, { String }, { OfGitMergetool })
	M.mergetool = command
end

--: OfGitMktag = { is = "git mktag", words = List(String), places = List(Place) }
--: extends(OfGitMktag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git mktag", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitMktag })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "mktag" }, list)
	 end
	--: is_function(command.call, { List(OfGitMktag) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitMktag })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitMktag })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitMktag })
	function command.strict() return made({ "--strict" }, {}) end
	--: is_function(command.strict, {  }, { OfGitMktag })
	M.mktag = command
end

--: OfGitMktree = { is = "git mktree", words = List(String), places = List(Place) }
--: extends(OfGitMktree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git mktree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitMktree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "mktree" }, list)
	 end
	--: is_function(command.call, { List(OfGitMktree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitMktree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitMktree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitMktree })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitMktree })
	function command.missing() return made({ "--missing" }, {}) end
	--: is_function(command.missing, {  }, { OfGitMktree })
	function command.batch() return made({ "--batch" }, {}) end
	--: is_function(command.batch, {  }, { OfGitMktree })
	M.mktree = command
end

--: OfGitMultiPackIndex = { is = "git multi-pack-index", words = List(String), places = List(Place) }
--: extends(OfGitMultiPackIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git multi-pack-index", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitMultiPackIndex })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "multi-pack-index" }, list)
	 end
	--: is_function(command.call, { List(OfGitMultiPackIndex) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitMultiPackIndex })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitMultiPackIndex })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitMultiPackIndex })
	function command.batch_size(value) return made({ "--batch-size=" .. words.text(value) }, {  }) end
	--: is_function(command.batch_size, { String }, { OfGitMultiPackIndex })
	function command.object_dir(value) return made({ "--object-dir=" .. value.path }, { value }) end
	--: is_function(command.object_dir, { Place }, { OfGitMultiPackIndex })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitMultiPackIndex })
	function command.no_progress() return made({ "--no-progress" }, {}) end
	--: is_function(command.no_progress, {  }, { OfGitMultiPackIndex })
	function command.preferred_pack(value) return made({ "--preferred-pack=" .. words.text(value) }, {  }) end
	--: is_function(command.preferred_pack, { String }, { OfGitMultiPackIndex })
	function command.bitmap() return made({ "--bitmap" }, {}) end
	--: is_function(command.bitmap, {  }, { OfGitMultiPackIndex })
	function command.no_bitmap() return made({ "--no-bitmap" }, {}) end
	--: is_function(command.no_bitmap, {  }, { OfGitMultiPackIndex })
	function command.stdin_packs() return made({ "--stdin-packs" }, {}) end
	--: is_function(command.stdin_packs, {  }, { OfGitMultiPackIndex })
	function command.refs_snapshot(value) return made({ "--refs-snapshot=" .. value.path }, { value }) end
	--: is_function(command.refs_snapshot, { Place }, { OfGitMultiPackIndex })
	function command.incremental() return made({ "--incremental" }, {}) end
	--: is_function(command.incremental, {  }, { OfGitMultiPackIndex })
	function command.write_chain_file() return made({ "--write-chain-file" }, {}) end
	--: is_function(command.write_chain_file, {  }, { OfGitMultiPackIndex })
	function command.no_write_chain_file() return made({ "--no-write-chain-file" }, {}) end
	--: is_function(command.no_write_chain_file, {  }, { OfGitMultiPackIndex })
	function command.base(value) return made({ "--base=" .. words.text(value) }, {  }) end
	--: is_function(command.base, { String }, { OfGitMultiPackIndex })
	M.multi_pack_index = command
end

--: OfGitMv = { is = "git mv", words = List(String), places = List(Place) }
--: extends(OfGitMv, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git mv", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitMv })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "mv" }, list)
	 end
	--: is_function(command.call, { List(OfGitMv) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitMv })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitMv })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitMv })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitMv })
	function command.k() return made({ "-k" }, {}) end
	--: is_function(command.k, {  }, { OfGitMv })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitMv })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitMv })
	M.mv = command
end

--: OfGitNameRev = { is = "git name-rev", words = List(String), places = List(Place) }
--: extends(OfGitNameRev, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git name-rev", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitNameRev })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "name-rev" }, list)
	 end
	--: is_function(command.call, { List(OfGitNameRev) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitNameRev })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitNameRev })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitNameRev })
	function command.tags() return made({ "--tags" }, {}) end
	--: is_function(command.tags, {  }, { OfGitNameRev })
	function command.refs(value) return made({ "--refs=" .. words.text(value) }, {  }) end
	--: is_function(command.refs, { String }, { OfGitNameRev })
	function command.exclude(value) return made({ "--exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfGitNameRev })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitNameRev })
	function command.annotate_stdin() return made({ "--annotate-stdin" }, {}) end
	--: is_function(command.annotate_stdin, {  }, { OfGitNameRev })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfGitNameRev })
	function command.no_undefined() return made({ "--no-undefined" }, {}) end
	--: is_function(command.no_undefined, {  }, { OfGitNameRev })
	function command.always() return made({ "--always" }, {}) end
	--: is_function(command.always, {  }, { OfGitNameRev })
	M.name_rev = command
end

--: OfGitNotes = { is = "git notes", words = List(String), places = List(Place) }
--: extends(OfGitNotes, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git notes", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitNotes })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "notes" }, list)
	 end
	--: is_function(command.call, { List(OfGitNotes) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitNotes })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitNotes })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitNotes })
	function command.e() return made({ "-e" }, {}) end
	--: is_function(command.e, {  }, { OfGitNotes })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitNotes })
	function command.message(value) return made({ "--message=" .. words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfGitNotes })
	function command.file(value) return made({ "--file=" .. value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfGitNotes })
	function command.reuse_message(value) return made({ "--reuse-message=" .. words.text(value) }, {  }) end
	--: is_function(command.reuse_message, { String }, { OfGitNotes })
	function command.reedit_message(value) return made({ "--reedit-message=" .. words.text(value) }, {  }) end
	--: is_function(command.reedit_message, { String }, { OfGitNotes })
	function command.allow_empty() return made({ "--allow-empty" }, {}) end
	--: is_function(command.allow_empty, {  }, { OfGitNotes })
	function command.separator(value) return made({ "--separator=" .. words.text(value) }, {  }) end
	--: is_function(command.separator, { String }, { OfGitNotes })
	function command.separator_() return made({ "--separator" }, {}) end
	--: is_function(command.separator_, {  }, { OfGitNotes })
	function command.no_separator() return made({ "--no-separator" }, {}) end
	--: is_function(command.no_separator, {  }, { OfGitNotes })
	function command.stripspace() return made({ "--stripspace" }, {}) end
	--: is_function(command.stripspace, {  }, { OfGitNotes })
	function command.no_stripspace() return made({ "--no-stripspace" }, {}) end
	--: is_function(command.no_stripspace, {  }, { OfGitNotes })
	function command.ref(value) return made({ "--ref=" .. words.text(value) }, {  }) end
	--: is_function(command.ref, { String }, { OfGitNotes })
	function command.ignore_missing() return made({ "--ignore-missing" }, {}) end
	--: is_function(command.ignore_missing, {  }, { OfGitNotes })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitNotes })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitNotes })
	function command.strategy(value) return made({ "--strategy=" .. words.text(value) }, {  }) end
	--: is_function(command.strategy, { String }, { OfGitNotes })
	function command.commit() return made({ "--commit" }, {}) end
	--: is_function(command.commit, {  }, { OfGitNotes })
	function command.abort() return made({ "--abort" }, {}) end
	--: is_function(command.abort, {  }, { OfGitNotes })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitNotes })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitNotes })
	M.notes = command
end

--: OfGitP4 = { is = "git p4", words = List(String), places = List(Place) }
--: extends(OfGitP4, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git p4", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitP4 })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "p4" }, list)
	 end
	--: is_function(command.call, { List(OfGitP4) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitP4 })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitP4 })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitP4 })
	function command.git_dir(value) return made({ "--git-dir", value.path }, { value }) end
	--: is_function(command.git_dir, { Place }, { OfGitP4 })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitP4 })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfGitP4 })
	function command.detect_branches() return made({ "--detect-branches" }, {}) end
	--: is_function(command.detect_branches, {  }, { OfGitP4 })
	function command.changesfile(value) return made({ "--changesfile", value.path }, { value }) end
	--: is_function(command.changesfile, { Place }, { OfGitP4 })
	function command.silent() return made({ "--silent" }, {}) end
	--: is_function(command.silent, {  }, { OfGitP4 })
	function command.detect_labels() return made({ "--detect-labels" }, {}) end
	--: is_function(command.detect_labels, {  }, { OfGitP4 })
	function command.import_labels() return made({ "--import-labels" }, {}) end
	--: is_function(command.import_labels, {  }, { OfGitP4 })
	function command.import_local() return made({ "--import-local" }, {}) end
	--: is_function(command.import_local, {  }, { OfGitP4 })
	function command.max_changes(value) return made({ "--max-changes", words.number(value) }, {  }) end
	--: is_function(command.max_changes, { Number }, { OfGitP4 })
	function command.changes_block_size(value) return made({ "--changes-block-size", words.number(value) }, {  }) end
	--: is_function(command.changes_block_size, { Number }, { OfGitP4 })
	function command.keep_path() return made({ "--keep-path" }, {}) end
	--: is_function(command.keep_path, {  }, { OfGitP4 })
	function command.use_client_spec() return made({ "--use-client-spec" }, {}) end
	--: is_function(command.use_client_spec, {  }, { OfGitP4 })
	function command.destination(value) return made({ "--destination", value.path }, { value }) end
	--: is_function(command.destination, { Place }, { OfGitP4 })
	function command.bare() return made({ "--bare" }, {}) end
	--: is_function(command.bare, {  }, { OfGitP4 })
	function command.origin(value) return made({ "--origin", words.text(value) }, {  }) end
	--: is_function(command.origin, { String }, { OfGitP4 })
	function command.M() return made({ "-M" }, {}) end
	--: is_function(command.M, {  }, { OfGitP4 })
	function command.preserve_user() return made({ "--preserve-user" }, {}) end
	--: is_function(command.preserve_user, {  }, { OfGitP4 })
	function command.export_labels() return made({ "--export-labels" }, {}) end
	--: is_function(command.export_labels, {  }, { OfGitP4 })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitP4 })
	function command.prepare_p4_only() return made({ "--prepare-p4-only" }, {}) end
	--: is_function(command.prepare_p4_only, {  }, { OfGitP4 })
	function command.shelve() return made({ "--shelve" }, {}) end
	--: is_function(command.shelve, {  }, { OfGitP4 })
	function command.update_shelve(value) return made({ "--update-shelve", words.text(value) }, {  }) end
	--: is_function(command.update_shelve, { String }, { OfGitP4 })
	function command.conflict(value) return made({ "--conflict=" .. value }, {  }) end
	--: is_function(command.conflict, { OneOf("ask", "skip", "quit") }, { OfGitP4 })
	function command.commit(value) return made({ "--commit", words.text(value) }, {  }) end
	--: is_function(command.commit, { String }, { OfGitP4 })
	function command.disable_rebase() return made({ "--disable-rebase" }, {}) end
	--: is_function(command.disable_rebase, {  }, { OfGitP4 })
	function command.disable_p4sync() return made({ "--disable-p4sync" }, {}) end
	--: is_function(command.disable_p4sync, {  }, { OfGitP4 })
	M.p4 = command
end

--: OfGitP4Clone = { is = "git p4 clone", words = List(String), places = List(Place) }
--: extends(OfGitP4Clone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git p4 clone", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitP4Clone })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "p4", "clone" }, list)
	 end
	--: is_function(command.call, { List(OfGitP4Clone) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitP4Clone })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitP4Clone })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitP4Clone })
	M.p4_clone = command
end

--: OfGitP4Rebase = { is = "git p4 rebase", words = List(String), places = List(Place) }
--: extends(OfGitP4Rebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git p4 rebase", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitP4Rebase })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "p4", "rebase" }, list)
	 end
	--: is_function(command.call, { List(OfGitP4Rebase) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitP4Rebase })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitP4Rebase })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitP4Rebase })
	M.p4_rebase = command
end

--: OfGitP4Submit = { is = "git p4 submit", words = List(String), places = List(Place) }
--: extends(OfGitP4Submit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git p4 submit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitP4Submit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "p4", "submit" }, list)
	 end
	--: is_function(command.call, { List(OfGitP4Submit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitP4Submit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitP4Submit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitP4Submit })
	M.p4_submit = command
end

--: OfGitP4Sync = { is = "git p4 sync", words = List(String), places = List(Place) }
--: extends(OfGitP4Sync, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git p4 sync", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitP4Sync })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "p4", "sync" }, list)
	 end
	--: is_function(command.call, { List(OfGitP4Sync) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitP4Sync })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitP4Sync })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitP4Sync })
	M.p4_sync = command
end

--: OfGitP4Unshelve = { is = "git p4 unshelve", words = List(String), places = List(Place) }
--: extends(OfGitP4Unshelve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git p4 unshelve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitP4Unshelve })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "p4", "unshelve" }, list)
	 end
	--: is_function(command.call, { List(OfGitP4Unshelve) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitP4Unshelve })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitP4Unshelve })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitP4Unshelve })
	M.p4_unshelve = command
end

--: OfGitPackObjects = { is = "git pack-objects", words = List(String), places = List(Place) }
--: extends(OfGitPackObjects, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git pack-objects", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitPackObjects })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "pack-objects" }, list)
	 end
	--: is_function(command.call, { List(OfGitPackObjects) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitPackObjects })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitPackObjects })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitPackObjects })
	function command.stdout() return made({ "--stdout" }, {}) end
	--: is_function(command.stdout, {  }, { OfGitPackObjects })
	function command.revs() return made({ "--revs" }, {}) end
	--: is_function(command.revs, {  }, { OfGitPackObjects })
	function command.unpacked() return made({ "--unpacked" }, {}) end
	--: is_function(command.unpacked, {  }, { OfGitPackObjects })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitPackObjects })
	function command.include_tag() return made({ "--include-tag" }, {}) end
	--: is_function(command.include_tag, {  }, { OfGitPackObjects })
	function command.stdin_packs(value) if value then return made({ "--stdin-packs=" .. words.text(value) }, {  }) end return made({ "--stdin-packs" }, {}) end
	--: is_function(command.stdin_packs, { Optional(String) }, { OfGitPackObjects })
	function command.cruft() return made({ "--cruft" }, {}) end
	--: is_function(command.cruft, {  }, { OfGitPackObjects })
	function command.cruft_expiration(value) return made({ "--cruft-expiration=" .. words.text(value) }, {  }) end
	--: is_function(command.cruft_expiration, { String }, { OfGitPackObjects })
	function command.window(value) return made({ "--window=" .. words.number(value) }, {  }) end
	--: is_function(command.window, { Number }, { OfGitPackObjects })
	function command.depth(value) return made({ "--depth=" .. words.number(value) }, {  }) end
	--: is_function(command.depth, { Number }, { OfGitPackObjects })
	function command.window_memory(value) return made({ "--window-memory=" .. words.number(value) }, {  }) end
	--: is_function(command.window_memory, { Number }, { OfGitPackObjects })
	function command.max_pack_size(value) return made({ "--max-pack-size=" .. words.number(value) }, {  }) end
	--: is_function(command.max_pack_size, { Number }, { OfGitPackObjects })
	function command.honor_pack_keep() return made({ "--honor-pack-keep" }, {}) end
	--: is_function(command.honor_pack_keep, {  }, { OfGitPackObjects })
	function command.keep_pack(value) return made({ "--keep-pack=" .. words.text(value) }, {  }) end
	--: is_function(command.keep_pack, { String }, { OfGitPackObjects })
	function command.incremental() return made({ "--incremental" }, {}) end
	--: is_function(command.incremental, {  }, { OfGitPackObjects })
	function command.local_() return made({ "--local" }, {}) end
	--: is_function(command.local_, {  }, { OfGitPackObjects })
	function command.non_empty() return made({ "--non-empty" }, {}) end
	--: is_function(command.non_empty, {  }, { OfGitPackObjects })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitPackObjects })
	function command.all_progress() return made({ "--all-progress" }, {}) end
	--: is_function(command.all_progress, {  }, { OfGitPackObjects })
	function command.all_progress_implied() return made({ "--all-progress-implied" }, {}) end
	--: is_function(command.all_progress_implied, {  }, { OfGitPackObjects })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGitPackObjects })
	function command.no_reuse_delta() return made({ "--no-reuse-delta" }, {}) end
	--: is_function(command.no_reuse_delta, {  }, { OfGitPackObjects })
	function command.no_reuse_object() return made({ "--no-reuse-object" }, {}) end
	--: is_function(command.no_reuse_object, {  }, { OfGitPackObjects })
	function command.compression(value) return made({ "--compression=" .. words.number(value) }, {  }) end
	--: is_function(command.compression, { Number }, { OfGitPackObjects })
	function command.sparse() return made({ "--sparse" }, {}) end
	--: is_function(command.sparse, {  }, { OfGitPackObjects })
	function command.no_sparse() return made({ "--no-sparse" }, {}) end
	--: is_function(command.no_sparse, {  }, { OfGitPackObjects })
	function command.thin() return made({ "--thin" }, {}) end
	--: is_function(command.thin, {  }, { OfGitPackObjects })
	function command.shallow() return made({ "--shallow" }, {}) end
	--: is_function(command.shallow, {  }, { OfGitPackObjects })
	function command.delta_base_offset() return made({ "--delta-base-offset" }, {}) end
	--: is_function(command.delta_base_offset, {  }, { OfGitPackObjects })
	function command.threads(value) return made({ "--threads=" .. words.number(value) }, {  }) end
	--: is_function(command.threads, { Number }, { OfGitPackObjects })
	function command.index_version(value) return made({ "--index-version=" .. words.text(value) }, {  }) end
	--: is_function(command.index_version, { String }, { OfGitPackObjects })
	function command.keep_true_parents() return made({ "--keep-true-parents" }, {}) end
	--: is_function(command.keep_true_parents, {  }, { OfGitPackObjects })
	function command.filter(value) return made({ "--filter=" .. words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfGitPackObjects })
	function command.no_filter() return made({ "--no-filter" }, {}) end
	--: is_function(command.no_filter, {  }, { OfGitPackObjects })
	function command.missing(value) return made({ "--missing=" .. words.text(value) }, {  }) end
	--: is_function(command.missing, { String }, { OfGitPackObjects })
	function command.exclude_promisor_objects() return made({ "--exclude-promisor-objects" }, {}) end
	--: is_function(command.exclude_promisor_objects, {  }, { OfGitPackObjects })
	function command.keep_unreachable() return made({ "--keep-unreachable" }, {}) end
	--: is_function(command.keep_unreachable, {  }, { OfGitPackObjects })
	function command.pack_loose_unreachable() return made({ "--pack-loose-unreachable" }, {}) end
	--: is_function(command.pack_loose_unreachable, {  }, { OfGitPackObjects })
	function command.unpack_unreachable() return made({ "--unpack-unreachable" }, {}) end
	--: is_function(command.unpack_unreachable, {  }, { OfGitPackObjects })
	function command.delta_islands() return made({ "--delta-islands" }, {}) end
	--: is_function(command.delta_islands, {  }, { OfGitPackObjects })
	function command.name_hash_version(value) return made({ "--name-hash-version=" .. words.number(value) }, {  }) end
	--: is_function(command.name_hash_version, { Number }, { OfGitPackObjects })
	function command.path_walk() return made({ "--path-walk" }, {}) end
	--: is_function(command.path_walk, {  }, { OfGitPackObjects })
	M.pack_objects = command
end

--: OfGitPackRedundant = { is = "git pack-redundant", words = List(String), places = List(Place) }
--: extends(OfGitPackRedundant, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git pack-redundant", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitPackRedundant })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "pack-redundant" }, list)
	 end
	--: is_function(command.call, { List(OfGitPackRedundant) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitPackRedundant })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitPackRedundant })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitPackRedundant })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitPackRedundant })
	function command.alt_odb() return made({ "--alt-odb" }, {}) end
	--: is_function(command.alt_odb, {  }, { OfGitPackRedundant })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitPackRedundant })
	M.pack_redundant = command
end

--: OfGitPackRefs = { is = "git pack-refs", words = List(String), places = List(Place) }
--: extends(OfGitPackRefs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git pack-refs", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitPackRefs })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "pack-refs" }, list)
	 end
	--: is_function(command.call, { List(OfGitPackRefs) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitPackRefs })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitPackRefs })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitPackRefs })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitPackRefs })
	function command.no_prune() return made({ "--no-prune" }, {}) end
	--: is_function(command.no_prune, {  }, { OfGitPackRefs })
	function command.auto() return made({ "--auto" }, {}) end
	--: is_function(command.auto, {  }, { OfGitPackRefs })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfGitPackRefs })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfGitPackRefs })
	M.pack_refs = command
end

--: OfGitPatchId = { is = "git patch-id", words = List(String), places = List(Place) }
--: extends(OfGitPatchId, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git patch-id", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitPatchId })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "patch-id" }, list)
	 end
	--: is_function(command.call, { List(OfGitPatchId) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitPatchId })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitPatchId })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitPatchId })
	function command.verbatim() return made({ "--verbatim" }, {}) end
	--: is_function(command.verbatim, {  }, { OfGitPatchId })
	function command.stable() return made({ "--stable" }, {}) end
	--: is_function(command.stable, {  }, { OfGitPatchId })
	function command.unstable() return made({ "--unstable" }, {}) end
	--: is_function(command.unstable, {  }, { OfGitPatchId })
	M.patch_id = command
end

--: OfGitPrune = { is = "git prune", words = List(String), places = List(Place) }
--: extends(OfGitPrune, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git prune", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitPrune })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "prune" }, list)
	 end
	--: is_function(command.call, { List(OfGitPrune) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitPrune })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitPrune })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitPrune })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitPrune })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitPrune })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitPrune })
	function command.expire(value) return made({ "--expire", words.text(value) }, {  }) end
	--: is_function(command.expire, { String }, { OfGitPrune })
	M.prune = command
end

--: OfGitPrunePacked = { is = "git prune-packed", words = List(String), places = List(Place) }
--: extends(OfGitPrunePacked, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git prune-packed", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitPrunePacked })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "prune-packed" }, list)
	 end
	--: is_function(command.call, { List(OfGitPrunePacked) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitPrunePacked })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitPrunePacked })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitPrunePacked })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitPrunePacked })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitPrunePacked })
	function command.dry_run_() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run_, {  }, { OfGitPrunePacked })
	function command.quiet_() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet_, {  }, { OfGitPrunePacked })
	M.prune_packed = command
end

--: OfGitPull = { is = "git pull", words = List(String), places = List(Place) }
--: extends(OfGitPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git pull", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitPull })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "pull" }, list)
	 end
	--: is_function(command.call, { List(OfGitPull) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitPull })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitPull })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitPull })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitPull })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitPull })
	function command.recurse_submodules(value) if value then return made({ "--recurse-submodules=" .. value }, {  }) end return made({ "--recurse-submodules" }, {}) end
	--: is_function(command.recurse_submodules, { Optional(OneOf("yes", "on-demand", "no")) }, { OfGitPull })
	function command.no_recurse_submodules() return made({ "--no-recurse-submodules" }, {}) end
	--: is_function(command.no_recurse_submodules, {  }, { OfGitPull })
	function command.commit() return made({ "--commit" }, {}) end
	--: is_function(command.commit, {  }, { OfGitPull })
	function command.no_commit() return made({ "--no-commit" }, {}) end
	--: is_function(command.no_commit, {  }, { OfGitPull })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfGitPull })
	function command.no_edit() return made({ "--no-edit" }, {}) end
	--: is_function(command.no_edit, {  }, { OfGitPull })
	function command.cleanup(value) return made({ "--cleanup=" .. words.text(value) }, {  }) end
	--: is_function(command.cleanup, { String }, { OfGitPull })
	function command.ff_only() return made({ "--ff-only" }, {}) end
	--: is_function(command.ff_only, {  }, { OfGitPull })
	function command.ff() return made({ "--ff" }, {}) end
	--: is_function(command.ff, {  }, { OfGitPull })
	function command.no_ff() return made({ "--no-ff" }, {}) end
	--: is_function(command.no_ff, {  }, { OfGitPull })
	function command.gpg_sign(value) if value then return made({ "--gpg-sign=" .. words.text(value) }, {  }) end return made({ "--gpg-sign" }, {}) end
	--: is_function(command.gpg_sign, { Optional(String) }, { OfGitPull })
	function command.no_gpg_sign() return made({ "--no-gpg-sign" }, {}) end
	--: is_function(command.no_gpg_sign, {  }, { OfGitPull })
	function command.log(value) if value then return made({ "--log=" .. words.number(value) }, {  }) end return made({ "--log" }, {}) end
	--: is_function(command.log, { Optional(Number) }, { OfGitPull })
	function command.no_log() return made({ "--no-log" }, {}) end
	--: is_function(command.no_log, {  }, { OfGitPull })
	function command.signoff() return made({ "--signoff" }, {}) end
	--: is_function(command.signoff, {  }, { OfGitPull })
	function command.no_signoff() return made({ "--no-signoff" }, {}) end
	--: is_function(command.no_signoff, {  }, { OfGitPull })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfGitPull })
	function command.no_stat() return made({ "--no-stat" }, {}) end
	--: is_function(command.no_stat, {  }, { OfGitPull })
	function command.compact_summary() return made({ "--compact-summary" }, {}) end
	--: is_function(command.compact_summary, {  }, { OfGitPull })
	function command.squash() return made({ "--squash" }, {}) end
	--: is_function(command.squash, {  }, { OfGitPull })
	function command.no_squash() return made({ "--no-squash" }, {}) end
	--: is_function(command.no_squash, {  }, { OfGitPull })
	function command.verify() return made({ "--verify" }, {}) end
	--: is_function(command.verify, {  }, { OfGitPull })
	function command.no_verify() return made({ "--no-verify" }, {}) end
	--: is_function(command.no_verify, {  }, { OfGitPull })
	function command.strategy(value) return made({ "--strategy=" .. words.text(value) }, {  }) end
	--: is_function(command.strategy, { String }, { OfGitPull })
	function command.strategy_option(value) return made({ "--strategy-option=" .. words.text(value) }, {  }) end
	--: is_function(command.strategy_option, { String }, { OfGitPull })
	function command.verify_signatures() return made({ "--verify-signatures" }, {}) end
	--: is_function(command.verify_signatures, {  }, { OfGitPull })
	function command.no_verify_signatures() return made({ "--no-verify-signatures" }, {}) end
	--: is_function(command.no_verify_signatures, {  }, { OfGitPull })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfGitPull })
	function command.no_summary() return made({ "--no-summary" }, {}) end
	--: is_function(command.no_summary, {  }, { OfGitPull })
	function command.autostash() return made({ "--autostash" }, {}) end
	--: is_function(command.autostash, {  }, { OfGitPull })
	function command.no_autostash() return made({ "--no-autostash" }, {}) end
	--: is_function(command.no_autostash, {  }, { OfGitPull })
	function command.allow_unrelated_histories() return made({ "--allow-unrelated-histories" }, {}) end
	--: is_function(command.allow_unrelated_histories, {  }, { OfGitPull })
	function command.rebase(value) if value then return made({ "--rebase=" .. value }, {  }) end return made({ "--rebase" }, {}) end
	--: is_function(command.rebase, { Optional(OneOf("true", "merges", "false", "interactive")) }, { OfGitPull })
	function command.no_rebase() return made({ "--no-rebase" }, {}) end
	--: is_function(command.no_rebase, {  }, { OfGitPull })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitPull })
	function command.no_all() return made({ "--no-all" }, {}) end
	--: is_function(command.no_all, {  }, { OfGitPull })
	function command.append() return made({ "--append" }, {}) end
	--: is_function(command.append, {  }, { OfGitPull })
	function command.atomic() return made({ "--atomic" }, {}) end
	--: is_function(command.atomic, {  }, { OfGitPull })
	function command.depth(value) return made({ "--depth=" .. words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGitPull })
	function command.deepen(value) return made({ "--deepen=" .. words.text(value) }, {  }) end
	--: is_function(command.deepen, { String }, { OfGitPull })
	function command.shallow_since(value) return made({ "--shallow-since=" .. words.text(value) }, {  }) end
	--: is_function(command.shallow_since, { String }, { OfGitPull })
	function command.shallow_exclude(value) return made({ "--shallow-exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.shallow_exclude, { String }, { OfGitPull })
	function command.unshallow() return made({ "--unshallow" }, {}) end
	--: is_function(command.unshallow, {  }, { OfGitPull })
	function command.update_shallow() return made({ "--update-shallow" }, {}) end
	--: is_function(command.update_shallow, {  }, { OfGitPull })
	function command.negotiation_restrict(value) return made({ "--negotiation-restrict=" .. words.text(value) }, {  }) end
	--: is_function(command.negotiation_restrict, { String }, { OfGitPull })
	function command.negotiation_tip(value) return made({ "--negotiation-tip=" .. words.text(value) }, {  }) end
	--: is_function(command.negotiation_tip, { String }, { OfGitPull })
	function command.negotiation_include(value) return made({ "--negotiation-include=" .. words.text(value) }, {  }) end
	--: is_function(command.negotiation_include, { String }, { OfGitPull })
	function command.negotiate_only() return made({ "--negotiate-only" }, {}) end
	--: is_function(command.negotiate_only, {  }, { OfGitPull })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitPull })
	function command.porcelain() return made({ "--porcelain" }, {}) end
	--: is_function(command.porcelain, {  }, { OfGitPull })
	function command.filter(value) return made({ "--filter=" .. words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfGitPull })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitPull })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfGitPull })
	function command.prefetch() return made({ "--prefetch" }, {}) end
	--: is_function(command.prefetch, {  }, { OfGitPull })
	function command.prune() return made({ "--prune" }, {}) end
	--: is_function(command.prune, {  }, { OfGitPull })
	function command.no_tags() return made({ "--no-tags" }, {}) end
	--: is_function(command.no_tags, {  }, { OfGitPull })
	function command.refmap(value) return made({ "--refmap=" .. words.text(value) }, {  }) end
	--: is_function(command.refmap, { String }, { OfGitPull })
	function command.tags() return made({ "--tags" }, {}) end
	--: is_function(command.tags, {  }, { OfGitPull })
	function command.jobs(value) return made({ "--jobs=" .. words.number(value) }, {  }) end
	--: is_function(command.jobs, { Number }, { OfGitPull })
	function command.set_upstream() return made({ "--set-upstream" }, {}) end
	--: is_function(command.set_upstream, {  }, { OfGitPull })
	function command.upload_pack(value) return made({ "--upload-pack", words.text(value) }, {  }) end
	--: is_function(command.upload_pack, { String }, { OfGitPull })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitPull })
	function command.server_option(value) return made({ "--server-option=" .. words.text(value) }, {  }) end
	--: is_function(command.server_option, { String }, { OfGitPull })
	function command.show_forced_updates() return made({ "--show-forced-updates" }, {}) end
	--: is_function(command.show_forced_updates, {  }, { OfGitPull })
	function command.no_show_forced_updates() return made({ "--no-show-forced-updates" }, {}) end
	--: is_function(command.no_show_forced_updates, {  }, { OfGitPull })
	function command.ipv4() return made({ "--ipv4" }, {}) end
	--: is_function(command.ipv4, {  }, { OfGitPull })
	function command.ipv6() return made({ "--ipv6" }, {}) end
	--: is_function(command.ipv6, {  }, { OfGitPull })
	M.pull = command
end

--: OfGitPush = { is = "git push", words = List(String), places = List(Place) }
--: extends(OfGitPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git push", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitPush })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "push" }, list)
	 end
	--: is_function(command.call, { List(OfGitPush) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitPush })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitPush })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitPush })
	function command.branches() return made({ "--branches" }, {}) end
	--: is_function(command.branches, {  }, { OfGitPush })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitPush })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitPush })
	function command.branches_() return made({ "--branches" }, {}) end
	--: is_function(command.branches_, {  }, { OfGitPush })
	function command.prune() return made({ "--prune" }, {}) end
	--: is_function(command.prune, {  }, { OfGitPush })
	function command.mirror() return made({ "--mirror" }, {}) end
	--: is_function(command.mirror, {  }, { OfGitPush })
	function command.dry_run_() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run_, {  }, { OfGitPush })
	function command.porcelain() return made({ "--porcelain" }, {}) end
	--: is_function(command.porcelain, {  }, { OfGitPush })
	function command.delete() return made({ "--delete" }, {}) end
	--: is_function(command.delete, {  }, { OfGitPush })
	function command.tags() return made({ "--tags" }, {}) end
	--: is_function(command.tags, {  }, { OfGitPush })
	function command.follow_tags() return made({ "--follow-tags" }, {}) end
	--: is_function(command.follow_tags, {  }, { OfGitPush })
	function command.signed() return made({ "--signed" }, {}) end
	--: is_function(command.signed, {  }, { OfGitPush })
	function command.no_signed() return made({ "--no-signed" }, {}) end
	--: is_function(command.no_signed, {  }, { OfGitPush })
	function command.signed_(value) return made({ "--signed=" .. value }, {  }) end
	--: is_function(command.signed_, { OneOf("true", "false", "if-asked") }, { OfGitPush })
	function command.atomic() return made({ "--atomic" }, {}) end
	--: is_function(command.atomic, {  }, { OfGitPush })
	function command.no_atomic() return made({ "--no-atomic" }, {}) end
	--: is_function(command.no_atomic, {  }, { OfGitPush })
	function command.push_option(value) return made({ "--push-option=" .. words.text(value) }, {  }) end
	--: is_function(command.push_option, { String }, { OfGitPush })
	function command.receive_pack(value) return made({ "--receive-pack=" .. words.text(value) }, {  }) end
	--: is_function(command.receive_pack, { String }, { OfGitPush })
	function command.exec(value) return made({ "--exec=" .. words.text(value) }, {  }) end
	--: is_function(command.exec, { String }, { OfGitPush })
	function command.force_with_lease() return made({ "--force-with-lease" }, {}) end
	--: is_function(command.force_with_lease, {  }, { OfGitPush })
	function command.no_force_with_lease() return made({ "--no-force-with-lease" }, {}) end
	--: is_function(command.no_force_with_lease, {  }, { OfGitPush })
	function command.force_with_lease_(value) return made({ "--force-with-lease=" .. words.text(value) }, {  }) end
	--: is_function(command.force_with_lease_, { String }, { OfGitPush })
	function command.force_with_lease__(value) return made({ "--force-with-lease=" .. words.text(value) }, {  }) end
	--: is_function(command.force_with_lease__, { String }, { OfGitPush })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitPush })
	function command.force_if_includes() return made({ "--force-if-includes" }, {}) end
	--: is_function(command.force_if_includes, {  }, { OfGitPush })
	function command.no_force_if_includes() return made({ "--no-force-if-includes" }, {}) end
	--: is_function(command.no_force_if_includes, {  }, { OfGitPush })
	function command.repo(value) return made({ "--repo=" .. words.text(value) }, {  }) end
	--: is_function(command.repo, { String }, { OfGitPush })
	function command.set_upstream() return made({ "--set-upstream" }, {}) end
	--: is_function(command.set_upstream, {  }, { OfGitPush })
	function command.thin() return made({ "--thin" }, {}) end
	--: is_function(command.thin, {  }, { OfGitPush })
	function command.no_thin() return made({ "--no-thin" }, {}) end
	--: is_function(command.no_thin, {  }, { OfGitPush })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitPush })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitPush })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitPush })
	function command.no_recurse_submodules() return made({ "--no-recurse-submodules" }, {}) end
	--: is_function(command.no_recurse_submodules, {  }, { OfGitPush })
	function command.recurse_submodules(value) return made({ "--recurse-submodules=" .. value }, {  }) end
	--: is_function(command.recurse_submodules, { OneOf("check", "on-demand", "only", "no") }, { OfGitPush })
	function command.verify() return made({ "--verify" }, {}) end
	--: is_function(command.verify, {  }, { OfGitPush })
	function command.no_verify() return made({ "--no-verify" }, {}) end
	--: is_function(command.no_verify, {  }, { OfGitPush })
	function command.ipv4() return made({ "--ipv4" }, {}) end
	--: is_function(command.ipv4, {  }, { OfGitPush })
	function command.ipv6() return made({ "--ipv6" }, {}) end
	--: is_function(command.ipv6, {  }, { OfGitPush })
	M.push = command
end

--: OfGitQuiltimport = { is = "git quiltimport", words = List(String), places = List(Place) }
--: extends(OfGitQuiltimport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git quiltimport", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitQuiltimport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "quiltimport" }, list)
	 end
	--: is_function(command.call, { List(OfGitQuiltimport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitQuiltimport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitQuiltimport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitQuiltimport })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitQuiltimport })
	function command.dry_run_() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run_, {  }, { OfGitQuiltimport })
	function command.author(value, value_2, value_3) return made({ "--author", words.text(value), words.text(value_2), words.text(value_3) }, {  }) end
	--: is_function(command.author, { String, String, String }, { OfGitQuiltimport })
	function command.patches(value) return made({ "--patches", value.path }, { value }) end
	--: is_function(command.patches, { Place }, { OfGitQuiltimport })
	function command.series(value) return made({ "--series", value.path }, { value }) end
	--: is_function(command.series, { Place }, { OfGitQuiltimport })
	function command.keep_non_patch() return made({ "--keep-non-patch" }, {}) end
	--: is_function(command.keep_non_patch, {  }, { OfGitQuiltimport })
	M.quiltimport = command
end

--: OfGitRangeDiff = { is = "git range-diff", words = List(String), places = List(Place) }
--: extends(OfGitRangeDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git range-diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRangeDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "range-diff" }, list)
	 end
	--: is_function(command.call, { List(OfGitRangeDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRangeDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRangeDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRangeDiff })
	function command.color(value) if value then return made({ "--color" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfGitRangeDiff })
	function command.no_color() return made({ "--no-color" }, {}) end
	--: is_function(command.no_color, {  }, { OfGitRangeDiff })
	function command.no_dual_color() return made({ "--no-dual-color" }, {}) end
	--: is_function(command.no_dual_color, {  }, { OfGitRangeDiff })
	function command.creation_factor(value) return made({ "--creation-factor=" .. words.text(value) }, {  }) end
	--: is_function(command.creation_factor, { String }, { OfGitRangeDiff })
	function command.left_only() return made({ "--left-only" }, {}) end
	--: is_function(command.left_only, {  }, { OfGitRangeDiff })
	function command.right_only() return made({ "--right-only" }, {}) end
	--: is_function(command.right_only, {  }, { OfGitRangeDiff })
	function command.diff_merges(value) return made({ "--diff-merges=" .. words.text(value) }, {  }) end
	--: is_function(command.diff_merges, { String }, { OfGitRangeDiff })
	function command.remerge_diff() return made({ "--remerge-diff" }, {}) end
	--: is_function(command.remerge_diff, {  }, { OfGitRangeDiff })
	function command.notes(value) if value then return made({ "--notes=" .. words.text(value) }, {  }) end return made({ "--notes" }, {}) end
	--: is_function(command.notes, { Optional(String) }, { OfGitRangeDiff })
	function command.no_notes() return made({ "--no-notes" }, {}) end
	--: is_function(command.no_notes, {  }, { OfGitRangeDiff })
	M.range_diff = command
end

--: OfGitReadTree = { is = "git read-tree", words = List(String), places = List(Place) }
--: extends(OfGitReadTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git read-tree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitReadTree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "read-tree" }, list)
	 end
	--: is_function(command.call, { List(OfGitReadTree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitReadTree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitReadTree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitReadTree })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfGitReadTree })
	function command.reset() return made({ "--reset" }, {}) end
	--: is_function(command.reset, {  }, { OfGitReadTree })
	function command.u() return made({ "-u" }, {}) end
	--: is_function(command.u, {  }, { OfGitReadTree })
	function command.i() return made({ "-i" }, {}) end
	--: is_function(command.i, {  }, { OfGitReadTree })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitReadTree })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfGitReadTree })
	function command.trivial() return made({ "--trivial" }, {}) end
	--: is_function(command.trivial, {  }, { OfGitReadTree })
	function command.aggressive() return made({ "--aggressive" }, {}) end
	--: is_function(command.aggressive, {  }, { OfGitReadTree })
	function command.prefix(value) return made({ "--prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.prefix, { String }, { OfGitReadTree })
	function command.index_output(value) return made({ "--index-output=" .. value.path }, { value }) end
	--: is_function(command.index_output, { Place }, { OfGitReadTree })
	function command.recurse_submodules() return made({ "--recurse-submodules" }, {}) end
	--: is_function(command.recurse_submodules, {  }, { OfGitReadTree })
	function command.no_recurse_submodules() return made({ "--no-recurse-submodules" }, {}) end
	--: is_function(command.no_recurse_submodules, {  }, { OfGitReadTree })
	function command.no_sparse_checkout() return made({ "--no-sparse-checkout" }, {}) end
	--: is_function(command.no_sparse_checkout, {  }, { OfGitReadTree })
	function command.empty() return made({ "--empty" }, {}) end
	--: is_function(command.empty, {  }, { OfGitReadTree })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitReadTree })
	M.read_tree = command
end

--: OfGitRebase = { is = "git rebase", words = List(String), places = List(Place) }
--: extends(OfGitRebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git rebase", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRebase })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "rebase" }, list)
	 end
	--: is_function(command.call, { List(OfGitRebase) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRebase })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRebase })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRebase })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfGitRebase })
	function command.exec(value) return made({ "--exec", words.text(value) }, {  }) end
	--: is_function(command.exec, { String }, { OfGitRebase })
	function command.continue() return made({ "--continue" }, {}) end
	--: is_function(command.continue, {  }, { OfGitRebase })
	function command.skip() return made({ "--skip" }, {}) end
	--: is_function(command.skip, {  }, { OfGitRebase })
	function command.abort() return made({ "--abort" }, {}) end
	--: is_function(command.abort, {  }, { OfGitRebase })
	function command.quit() return made({ "--quit" }, {}) end
	--: is_function(command.quit, {  }, { OfGitRebase })
	function command.edit_todo() return made({ "--edit-todo" }, {}) end
	--: is_function(command.edit_todo, {  }, { OfGitRebase })
	function command.show_current_patch() return made({ "--show-current-patch" }, {}) end
	--: is_function(command.show_current_patch, {  }, { OfGitRebase })
	function command.onto(value) return made({ "--onto", words.text(value) }, {  }) end
	--: is_function(command.onto, { String }, { OfGitRebase })
	function command.keep_base() return made({ "--keep-base" }, {}) end
	--: is_function(command.keep_base, {  }, { OfGitRebase })
	function command.apply() return made({ "--apply" }, {}) end
	--: is_function(command.apply, {  }, { OfGitRebase })
	function command.empty(value) return made({ "--empty=" .. value }, {  }) end
	--: is_function(command.empty, { OneOf("drop", "keep", "stop") }, { OfGitRebase })
	function command.no_keep_empty() return made({ "--no-keep-empty" }, {}) end
	--: is_function(command.no_keep_empty, {  }, { OfGitRebase })
	function command.keep_empty() return made({ "--keep-empty" }, {}) end
	--: is_function(command.keep_empty, {  }, { OfGitRebase })
	function command.reapply_cherry_picks() return made({ "--reapply-cherry-picks" }, {}) end
	--: is_function(command.reapply_cherry_picks, {  }, { OfGitRebase })
	function command.no_reapply_cherry_picks() return made({ "--no-reapply-cherry-picks" }, {}) end
	--: is_function(command.no_reapply_cherry_picks, {  }, { OfGitRebase })
	function command.allow_empty_message() return made({ "--allow-empty-message" }, {}) end
	--: is_function(command.allow_empty_message, {  }, { OfGitRebase })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfGitRebase })
	function command.strategy(value) return made({ "--strategy=" .. words.text(value) }, {  }) end
	--: is_function(command.strategy, { String }, { OfGitRebase })
	function command.strategy_option(value) return made({ "--strategy-option=" .. words.text(value) }, {  }) end
	--: is_function(command.strategy_option, { String }, { OfGitRebase })
	function command.rerere_autoupdate() return made({ "--rerere-autoupdate" }, {}) end
	--: is_function(command.rerere_autoupdate, {  }, { OfGitRebase })
	function command.no_rerere_autoupdate() return made({ "--no-rerere-autoupdate" }, {}) end
	--: is_function(command.no_rerere_autoupdate, {  }, { OfGitRebase })
	function command.gpg_sign(value) if value then return made({ "--gpg-sign=" .. words.text(value) }, {  }) end return made({ "--gpg-sign" }, {}) end
	--: is_function(command.gpg_sign, { Optional(String) }, { OfGitRebase })
	function command.no_gpg_sign() return made({ "--no-gpg-sign" }, {}) end
	--: is_function(command.no_gpg_sign, {  }, { OfGitRebase })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitRebase })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitRebase })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfGitRebase })
	function command.no_stat() return made({ "--no-stat" }, {}) end
	--: is_function(command.no_stat, {  }, { OfGitRebase })
	function command.no_verify() return made({ "--no-verify" }, {}) end
	--: is_function(command.no_verify, {  }, { OfGitRebase })
	function command.verify() return made({ "--verify" }, {}) end
	--: is_function(command.verify, {  }, { OfGitRebase })
	function command.C(value) return made({ "-C" .. words.number(value) }, {  }) end
	--: is_function(command.C, { Number }, { OfGitRebase })
	function command.no_ff() return made({ "--no-ff" }, {}) end
	--: is_function(command.no_ff, {  }, { OfGitRebase })
	function command.force_rebase() return made({ "--force-rebase" }, {}) end
	--: is_function(command.force_rebase, {  }, { OfGitRebase })
	function command.fork_point() return made({ "--fork-point" }, {}) end
	--: is_function(command.fork_point, {  }, { OfGitRebase })
	function command.no_fork_point() return made({ "--no-fork-point" }, {}) end
	--: is_function(command.no_fork_point, {  }, { OfGitRebase })
	function command.ignore_whitespace() return made({ "--ignore-whitespace" }, {}) end
	--: is_function(command.ignore_whitespace, {  }, { OfGitRebase })
	function command.whitespace(value) return made({ "--whitespace=" .. words.text(value) }, {  }) end
	--: is_function(command.whitespace, { String }, { OfGitRebase })
	function command.committer_date_is_author_date() return made({ "--committer-date-is-author-date" }, {}) end
	--: is_function(command.committer_date_is_author_date, {  }, { OfGitRebase })
	function command.ignore_date() return made({ "--ignore-date" }, {}) end
	--: is_function(command.ignore_date, {  }, { OfGitRebase })
	function command.reset_author_date() return made({ "--reset-author-date" }, {}) end
	--: is_function(command.reset_author_date, {  }, { OfGitRebase })
	function command.signoff() return made({ "--signoff" }, {}) end
	--: is_function(command.signoff, {  }, { OfGitRebase })
	function command.trailer(value) return made({ "--trailer=" .. words.text(value) }, {  }) end
	--: is_function(command.trailer, { String }, { OfGitRebase })
	function command.interactive_() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive_, {  }, { OfGitRebase })
	function command.rebase_merges(value) if value then return made({ "--rebase-merges=" .. value }, {  }) end return made({ "--rebase-merges" }, {}) end
	--: is_function(command.rebase_merges, { Optional(OneOf("rebase-cousins", "no-rebase-cousins")) }, { OfGitRebase })
	function command.no_rebase_merges() return made({ "--no-rebase-merges" }, {}) end
	--: is_function(command.no_rebase_merges, {  }, { OfGitRebase })
	function command.exec_(value) return made({ "--exec", words.text(value) }, {  }) end
	--: is_function(command.exec_, { String }, { OfGitRebase })
	function command.root() return made({ "--root" }, {}) end
	--: is_function(command.root, {  }, { OfGitRebase })
	function command.autosquash() return made({ "--autosquash" }, {}) end
	--: is_function(command.autosquash, {  }, { OfGitRebase })
	function command.no_autosquash() return made({ "--no-autosquash" }, {}) end
	--: is_function(command.no_autosquash, {  }, { OfGitRebase })
	function command.autostash() return made({ "--autostash" }, {}) end
	--: is_function(command.autostash, {  }, { OfGitRebase })
	function command.no_autostash() return made({ "--no-autostash" }, {}) end
	--: is_function(command.no_autostash, {  }, { OfGitRebase })
	function command.reschedule_failed_exec() return made({ "--reschedule-failed-exec" }, {}) end
	--: is_function(command.reschedule_failed_exec, {  }, { OfGitRebase })
	function command.no_reschedule_failed_exec() return made({ "--no-reschedule-failed-exec" }, {}) end
	--: is_function(command.no_reschedule_failed_exec, {  }, { OfGitRebase })
	function command.update_refs() return made({ "--update-refs" }, {}) end
	--: is_function(command.update_refs, {  }, { OfGitRebase })
	function command.no_update_refs() return made({ "--no-update-refs" }, {}) end
	--: is_function(command.no_update_refs, {  }, { OfGitRebase })
	M.rebase = command
end

--: OfGitReceivePack = { is = "git receive-pack", words = List(String), places = List(Place) }
--: extends(OfGitReceivePack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git receive-pack", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitReceivePack })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "receive-pack" }, list)
	 end
	--: is_function(command.call, { List(OfGitReceivePack) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitReceivePack })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitReceivePack })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitReceivePack })
	function command.http_backend_info_refs() return made({ "--http-backend-info-refs" }, {}) end
	--: is_function(command.http_backend_info_refs, {  }, { OfGitReceivePack })
	function command.skip_connectivity_check() return made({ "--skip-connectivity-check" }, {}) end
	--: is_function(command.skip_connectivity_check, {  }, { OfGitReceivePack })
	M.receive_pack = command
end

--: OfGitReflog = { is = "git reflog", words = List(String), places = List(Place) }
--: extends(OfGitReflog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git reflog", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitReflog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "reflog" }, list)
	 end
	--: is_function(command.call, { List(OfGitReflog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitReflog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitReflog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitReflog })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitReflog })
	function command.single_worktree() return made({ "--single-worktree" }, {}) end
	--: is_function(command.single_worktree, {  }, { OfGitReflog })
	function command.expire(value) return made({ "--expire=" .. words.text(value) }, {  }) end
	--: is_function(command.expire, { String }, { OfGitReflog })
	function command.expire_unreachable(value) return made({ "--expire-unreachable=" .. words.text(value) }, {  }) end
	--: is_function(command.expire_unreachable, { String }, { OfGitReflog })
	function command.updateref() return made({ "--updateref" }, {}) end
	--: is_function(command.updateref, {  }, { OfGitReflog })
	function command.rewrite() return made({ "--rewrite" }, {}) end
	--: is_function(command.rewrite, {  }, { OfGitReflog })
	function command.stale_fix() return made({ "--stale-fix" }, {}) end
	--: is_function(command.stale_fix, {  }, { OfGitReflog })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitReflog })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitReflog })
	M.reflog = command
end

--: OfGitRefs = { is = "git refs", words = List(String), places = List(Place) }
--: extends(OfGitRefs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git refs", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRefs })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "refs" }, list)
	 end
	--: is_function(command.call, { List(OfGitRefs) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRefs })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRefs })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRefs })
	function command.no_reflog() return made({ "--no-reflog" }, {}) end
	--: is_function(command.no_reflog, {  }, { OfGitRefs })
	function command.perl() return made({ "--perl" }, {}) end
	--: is_function(command.perl, {  }, { OfGitRefs })
	function command.python() return made({ "--python" }, {}) end
	--: is_function(command.python, {  }, { OfGitRefs })
	function command.tcl() return made({ "--tcl" }, {}) end
	--: is_function(command.tcl, {  }, { OfGitRefs })
	function command.ref_format(value) return made({ "--ref-format=" .. words.text(value) }, {  }) end
	--: is_function(command.ref_format, { String }, { OfGitRefs })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitRefs })
	function command.reflog() return made({ "--reflog" }, {}) end
	--: is_function(command.reflog, {  }, { OfGitRefs })
	function command.no_reflog_() return made({ "--no-reflog" }, {}) end
	--: is_function(command.no_reflog_, {  }, { OfGitRefs })
	function command.strict() return made({ "--strict" }, {}) end
	--: is_function(command.strict, {  }, { OfGitRefs })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitRefs })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitRefs })
	function command.count(value) return made({ "--count=" .. words.number(value) }, {  }) end
	--: is_function(command.count, { Number }, { OfGitRefs })
	function command.sort(value) return made({ "--sort=" .. words.text(value) }, {  }) end
	--: is_function(command.sort, { String }, { OfGitRefs })
	function command.format(value) if value then return made({ "--format=" .. words.text(value) }, {  }) end return made({ "--format" }, {}) end
	--: is_function(command.format, { Optional(String) }, { OfGitRefs })
	function command.color(value) if value then return made({ "--color=" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfGitRefs })
	function command.shell() return made({ "--shell" }, {}) end
	--: is_function(command.shell, {  }, { OfGitRefs })
	function command.perl_() return made({ "--perl" }, {}) end
	--: is_function(command.perl_, {  }, { OfGitRefs })
	function command.python_() return made({ "--python" }, {}) end
	--: is_function(command.python_, {  }, { OfGitRefs })
	function command.tcl_() return made({ "--tcl" }, {}) end
	--: is_function(command.tcl_, {  }, { OfGitRefs })
	function command.points_at(value) return made({ "--points-at=" .. words.text(value) }, {  }) end
	--: is_function(command.points_at, { String }, { OfGitRefs })
	function command.merged(value) if value then return made({ "--merged=" .. words.text(value) }, {  }) end return made({ "--merged" }, {}) end
	--: is_function(command.merged, { Optional(String) }, { OfGitRefs })
	function command.no_merged(value) if value then return made({ "--no-merged=" .. words.text(value) }, {  }) end return made({ "--no-merged" }, {}) end
	--: is_function(command.no_merged, { Optional(String) }, { OfGitRefs })
	function command.contains(value) if value then return made({ "--contains=" .. words.text(value) }, {  }) end return made({ "--contains" }, {}) end
	--: is_function(command.contains, { Optional(String) }, { OfGitRefs })
	function command.no_contains(value) if value then return made({ "--no-contains=" .. words.text(value) }, {  }) end return made({ "--no-contains" }, {}) end
	--: is_function(command.no_contains, { Optional(String) }, { OfGitRefs })
	function command.ignore_case() return made({ "--ignore-case" }, {}) end
	--: is_function(command.ignore_case, {  }, { OfGitRefs })
	function command.omit_empty() return made({ "--omit-empty" }, {}) end
	--: is_function(command.omit_empty, {  }, { OfGitRefs })
	function command.exclude(value) return made({ "--exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfGitRefs })
	function command.include_root_refs() return made({ "--include-root-refs" }, {}) end
	--: is_function(command.include_root_refs, {  }, { OfGitRefs })
	function command.start_after(value) return made({ "--start-after=" .. words.text(value) }, {  }) end
	--: is_function(command.start_after, { String }, { OfGitRefs })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitRefs })
	function command.no_prune() return made({ "--no-prune" }, {}) end
	--: is_function(command.no_prune, {  }, { OfGitRefs })
	function command.auto() return made({ "--auto" }, {}) end
	--: is_function(command.auto, {  }, { OfGitRefs })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfGitRefs })
	function command.create_reflog() return made({ "--create-reflog" }, {}) end
	--: is_function(command.create_reflog, {  }, { OfGitRefs })
	function command.message(value) return made({ "--message=" .. words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfGitRefs })
	function command.no_deref() return made({ "--no-deref" }, {}) end
	--: is_function(command.no_deref, {  }, { OfGitRefs })
	M.refs = command
end

--: OfGitRemote = { is = "git remote", words = List(String), places = List(Place) }
--: extends(OfGitRemote, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git remote", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRemote })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "remote" }, list)
	 end
	--: is_function(command.call, { List(OfGitRemote) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRemote })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRemote })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRemote })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitRemote })
	function command.t(value) return made({ "-t", words.text(value) }, {  }) end
	--: is_function(command.t, { String }, { OfGitRemote })
	function command.m(value) return made({ "-m", words.text(value) }, {  }) end
	--: is_function(command.m, { String }, { OfGitRemote })
	function command.f() return made({ "-f" }, {}) end
	--: is_function(command.f, {  }, { OfGitRemote })
	function command.mirror(value) return made({ "--mirror" .. value }, {  }) end
	--: is_function(command.mirror, { OneOf("fetch", "push") }, { OfGitRemote })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGitRemote })
	function command.auto() return made({ "--auto" }, {}) end
	--: is_function(command.auto, {  }, { OfGitRemote })
	function command.d() return made({ "-d" }, {}) end
	--: is_function(command.d, {  }, { OfGitRemote })
	function command.delete() return made({ "--delete" }, {}) end
	--: is_function(command.delete, {  }, { OfGitRemote })
	function command.add() return made({ "--add" }, {}) end
	--: is_function(command.add, {  }, { OfGitRemote })
	function command.push() return made({ "--push" }, {}) end
	--: is_function(command.push, {  }, { OfGitRemote })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitRemote })
	function command.n() return made({ "-n" }, {}) end
	--: is_function(command.n, {  }, { OfGitRemote })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitRemote })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfGitRemote })
	function command.prune() return made({ "--prune" }, {}) end
	--: is_function(command.prune, {  }, { OfGitRemote })
	function command.verbose_() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose_, {  }, { OfGitRemote })
	M.remote = command
end

--: OfGitRepack = { is = "git repack", words = List(String), places = List(Place) }
--: extends(OfGitRepack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git repack", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRepack })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "repack" }, list)
	 end
	--: is_function(command.call, { List(OfGitRepack) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRepack })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRepack })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRepack })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGitRepack })
	function command.A() return made({ "-A" }, {}) end
	--: is_function(command.A, {  }, { OfGitRepack })
	function command.d() return made({ "-d" }, {}) end
	--: is_function(command.d, {  }, { OfGitRepack })
	function command.cruft() return made({ "--cruft" }, {}) end
	--: is_function(command.cruft, {  }, { OfGitRepack })
	function command.cruft_expiration(value) return made({ "--cruft-expiration=" .. words.text(value) }, {  }) end
	--: is_function(command.cruft_expiration, { String }, { OfGitRepack })
	function command.max_cruft_size(value) return made({ "--max-cruft-size=" .. words.number(value) }, {  }) end
	--: is_function(command.max_cruft_size, { Number }, { OfGitRepack })
	function command.combine_cruft_below_size(value) return made({ "--combine-cruft-below-size=" .. words.number(value) }, {  }) end
	--: is_function(command.combine_cruft_below_size, { Number }, { OfGitRepack })
	function command.expire_to(value) return made({ "--expire-to=" .. value.path }, { value }) end
	--: is_function(command.expire_to, { Place }, { OfGitRepack })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfGitRepack })
	function command.f() return made({ "-f" }, {}) end
	--: is_function(command.f, {  }, { OfGitRepack })
	function command.F() return made({ "-F" }, {}) end
	--: is_function(command.F, {  }, { OfGitRepack })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitRepack })
	function command.n() return made({ "-n" }, {}) end
	--: is_function(command.n, {  }, { OfGitRepack })
	function command.window(value) return made({ "--window=" .. words.number(value) }, {  }) end
	--: is_function(command.window, { Number }, { OfGitRepack })
	function command.depth(value) return made({ "--depth=" .. words.number(value) }, {  }) end
	--: is_function(command.depth, { Number }, { OfGitRepack })
	function command.threads(value) return made({ "--threads=" .. words.number(value) }, {  }) end
	--: is_function(command.threads, { Number }, { OfGitRepack })
	function command.window_memory(value) return made({ "--window-memory=" .. words.number(value) }, {  }) end
	--: is_function(command.window_memory, { Number }, { OfGitRepack })
	function command.max_pack_size(value) return made({ "--max-pack-size=" .. words.number(value) }, {  }) end
	--: is_function(command.max_pack_size, { Number }, { OfGitRepack })
	function command.filter(value) return made({ "--filter=" .. words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfGitRepack })
	function command.filter_to(value) return made({ "--filter-to=" .. value.path }, { value }) end
	--: is_function(command.filter_to, { Place }, { OfGitRepack })
	function command.drop_filtered() return made({ "--drop-filtered" }, {}) end
	--: is_function(command.drop_filtered, {  }, { OfGitRepack })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitRepack })
	function command.write_bitmap_index() return made({ "--write-bitmap-index" }, {}) end
	--: is_function(command.write_bitmap_index, {  }, { OfGitRepack })
	function command.pack_kept_objects() return made({ "--pack-kept-objects" }, {}) end
	--: is_function(command.pack_kept_objects, {  }, { OfGitRepack })
	function command.keep_pack(value) return made({ "--keep-pack=" .. words.text(value) }, {  }) end
	--: is_function(command.keep_pack, { String }, { OfGitRepack })
	function command.unpack_unreachable(value) return made({ "--unpack-unreachable=" .. words.text(value) }, {  }) end
	--: is_function(command.unpack_unreachable, { String }, { OfGitRepack })
	function command.keep_unreachable() return made({ "--keep-unreachable" }, {}) end
	--: is_function(command.keep_unreachable, {  }, { OfGitRepack })
	function command.delta_islands() return made({ "--delta-islands" }, {}) end
	--: is_function(command.delta_islands, {  }, { OfGitRepack })
	function command.geometric(value) return made({ "--geometric=" .. words.text(value) }, {  }) end
	--: is_function(command.geometric, { String }, { OfGitRepack })
	function command.write_midx(value) if value then return made({ "--write-midx=" .. words.text(value) }, {  }) end return made({ "--write-midx" }, {}) end
	--: is_function(command.write_midx, { Optional(String) }, { OfGitRepack })
	function command.name_hash_version(value) return made({ "--name-hash-version=" .. words.number(value) }, {  }) end
	--: is_function(command.name_hash_version, { Number }, { OfGitRepack })
	function command.path_walk() return made({ "--path-walk" }, {}) end
	--: is_function(command.path_walk, {  }, { OfGitRepack })
	M.repack = command
end

--: OfGitReplace = { is = "git replace", words = List(String), places = List(Place) }
--: extends(OfGitReplace, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git replace", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitReplace })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "replace" }, list)
	 end
	--: is_function(command.call, { List(OfGitReplace) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitReplace })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitReplace })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitReplace })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitReplace })
	function command.delete() return made({ "--delete" }, {}) end
	--: is_function(command.delete, {  }, { OfGitReplace })
	function command.edit(value) return made({ "--edit", words.text(value) }, {  }) end
	--: is_function(command.edit, { String }, { OfGitReplace })
	function command.raw_() return made({ "--raw" }, {}) end
	--: is_function(command.raw_, {  }, { OfGitReplace })
	function command.graft(values) local list = { "--graft" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.graft, { List(String) }, { OfGitReplace })
	function command.convert_graft_file() return made({ "--convert-graft-file" }, {}) end
	--: is_function(command.convert_graft_file, {  }, { OfGitReplace })
	function command.list(value) return made({ "--list", words.text(value) }, {  }) end
	--: is_function(command.list, { String }, { OfGitReplace })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfGitReplace })
	M.replace = command
end

--: OfGitRepo = { is = "git repo", words = List(String), places = List(Place) }
--: extends(OfGitRepo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git repo", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRepo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "repo" }, list)
	 end
	--: is_function(command.call, { List(OfGitRepo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRepo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRepo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRepo })
	function command.format(value) return made({ "--format" .. value }, {  }) end
	--: is_function(command.format, { OneOf("lines", "nul") }, { OfGitRepo })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitRepo })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitRepo })
	function command.keys() return made({ "--keys" }, {}) end
	--: is_function(command.keys, {  }, { OfGitRepo })
	M.repo = command
end

--: OfGitRepoInfo = { is = "git repo info", words = List(String), places = List(Place) }
--: extends(OfGitRepoInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git repo info", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRepoInfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "repo", "info" }, list)
	 end
	--: is_function(command.call, { List(OfGitRepoInfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRepoInfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRepoInfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRepoInfo })
	function command.format(value) return made({ "--format" .. value }, {  }) end
	--: is_function(command.format, { OneOf("lines", "nul") }, { OfGitRepoInfo })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitRepoInfo })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitRepoInfo })
	function command.keys() return made({ "--keys" }, {}) end
	--: is_function(command.keys, {  }, { OfGitRepoInfo })
	M.repo_info = command
end

--: OfGitRepoStructure = { is = "git repo structure", words = List(String), places = List(Place) }
--: extends(OfGitRepoStructure, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git repo structure", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRepoStructure })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "repo", "structure" }, list)
	 end
	--: is_function(command.call, { List(OfGitRepoStructure) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRepoStructure })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRepoStructure })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRepoStructure })
	function command.format(value) return made({ "--format" .. value }, {  }) end
	--: is_function(command.format, { OneOf("table", "lines", "nul") }, { OfGitRepoStructure })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitRepoStructure })
	M.repo_structure = command
end

--: OfGitRequestPull = { is = "git request-pull", words = List(String), places = List(Place) }
--: extends(OfGitRequestPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git request-pull", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRequestPull })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "request-pull" }, list)
	 end
	--: is_function(command.call, { List(OfGitRequestPull) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRequestPull })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRequestPull })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRequestPull })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfGitRequestPull })
	M.request_pull = command
end

--: OfGitRerere = { is = "git rerere", words = List(String), places = List(Place) }
--: extends(OfGitRerere, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git rerere", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRerere })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "rerere" }, list)
	 end
	--: is_function(command.call, { List(OfGitRerere) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRerere })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRerere })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRerere })
	M.rerere = command
end

--: OfGitRerereClear = { is = "git rerere clear", words = List(String), places = List(Place) }
--: extends(OfGitRerereClear, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git rerere clear", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRerereClear })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "rerere", "clear" }, list)
	 end
	--: is_function(command.call, { List(OfGitRerereClear) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRerereClear })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRerereClear })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRerereClear })
	M.rerere_clear = command
end

--: OfGitRerereDiff = { is = "git rerere diff", words = List(String), places = List(Place) }
--: extends(OfGitRerereDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git rerere diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRerereDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "rerere", "diff" }, list)
	 end
	--: is_function(command.call, { List(OfGitRerereDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRerereDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRerereDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRerereDiff })
	M.rerere_diff = command
end

--: OfGitRerereForget = { is = "git rerere forget", words = List(String), places = List(Place) }
--: extends(OfGitRerereForget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git rerere forget", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRerereForget })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "rerere", "forget" }, list)
	 end
	--: is_function(command.call, { List(OfGitRerereForget) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRerereForget })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRerereForget })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRerereForget })
	M.rerere_forget = command
end

--: OfGitRerereGc = { is = "git rerere gc", words = List(String), places = List(Place) }
--: extends(OfGitRerereGc, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git rerere gc", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRerereGc })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "rerere", "gc" }, list)
	 end
	--: is_function(command.call, { List(OfGitRerereGc) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRerereGc })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRerereGc })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRerereGc })
	M.rerere_gc = command
end

--: OfGitRerereRemaining = { is = "git rerere remaining", words = List(String), places = List(Place) }
--: extends(OfGitRerereRemaining, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git rerere remaining", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRerereRemaining })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "rerere", "remaining" }, list)
	 end
	--: is_function(command.call, { List(OfGitRerereRemaining) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRerereRemaining })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRerereRemaining })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRerereRemaining })
	M.rerere_remaining = command
end

--: OfGitRerereStatus = { is = "git rerere status", words = List(String), places = List(Place) }
--: extends(OfGitRerereStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git rerere status", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRerereStatus })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "rerere", "status" }, list)
	 end
	--: is_function(command.call, { List(OfGitRerereStatus) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRerereStatus })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRerereStatus })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRerereStatus })
	M.rerere_status = command
end

--: OfGitReset = { is = "git reset", words = List(String), places = List(Place) }
--: extends(OfGitReset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git reset", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitReset })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "reset" }, list)
	 end
	--: is_function(command.call, { List(OfGitReset) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitReset })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitReset })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitReset })
	function command.N() return made({ "-N" }, {}) end
	--: is_function(command.N, {  }, { OfGitReset })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitReset })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfGitReset })
	function command.mixed() return made({ "--mixed" }, {}) end
	--: is_function(command.mixed, {  }, { OfGitReset })
	function command.soft() return made({ "--soft" }, {}) end
	--: is_function(command.soft, {  }, { OfGitReset })
	function command.hard() return made({ "--hard" }, {}) end
	--: is_function(command.hard, {  }, { OfGitReset })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfGitReset })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfGitReset })
	function command.recurse_submodules() return made({ "--recurse-submodules" }, {}) end
	--: is_function(command.recurse_submodules, {  }, { OfGitReset })
	function command.no_recurse_submodules() return made({ "--no-recurse-submodules" }, {}) end
	--: is_function(command.no_recurse_submodules, {  }, { OfGitReset })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitReset })
	function command.refresh() return made({ "--refresh" }, {}) end
	--: is_function(command.refresh, {  }, { OfGitReset })
	function command.no_refresh() return made({ "--no-refresh" }, {}) end
	--: is_function(command.no_refresh, {  }, { OfGitReset })
	function command.pathspec_from_file(value) return made({ "--pathspec-from-file=" .. value.path }, { value }) end
	--: is_function(command.pathspec_from_file, { Place }, { OfGitReset })
	function command.pathspec_file_nul() return made({ "--pathspec-file-nul" }, {}) end
	--: is_function(command.pathspec_file_nul, {  }, { OfGitReset })
	function command.unified(value) return made({ "--unified=" .. words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfGitReset })
	function command.inter_hunk_context(value) return made({ "--inter-hunk-context=" .. words.number(value) }, {  }) end
	--: is_function(command.inter_hunk_context, { Number }, { OfGitReset })
	M.reset = command
end

--: OfGitRestore = { is = "git restore", words = List(String), places = List(Place) }
--: extends(OfGitRestore, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git restore", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRestore })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "restore" }, list)
	 end
	--: is_function(command.call, { List(OfGitRestore) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRestore })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRestore })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRestore })
	function command.source(value) return made({ "--source=" .. words.text(value) }, {  }) end
	--: is_function(command.source, { String }, { OfGitRestore })
	function command.staged() return made({ "--staged" }, {}) end
	--: is_function(command.staged, {  }, { OfGitRestore })
	function command.worktree() return made({ "--worktree" }, {}) end
	--: is_function(command.worktree, {  }, { OfGitRestore })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitRestore })
	function command.source_(value) return made({ "--source=" .. words.text(value) }, {  }) end
	--: is_function(command.source_, { String }, { OfGitRestore })
	function command.patch_() return made({ "--patch" }, {}) end
	--: is_function(command.patch_, {  }, { OfGitRestore })
	function command.unified(value) return made({ "--unified=" .. words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfGitRestore })
	function command.inter_hunk_context(value) return made({ "--inter-hunk-context=" .. words.number(value) }, {  }) end
	--: is_function(command.inter_hunk_context, { Number }, { OfGitRestore })
	function command.worktree_() return made({ "--worktree" }, {}) end
	--: is_function(command.worktree_, {  }, { OfGitRestore })
	function command.staged_() return made({ "--staged" }, {}) end
	--: is_function(command.staged_, {  }, { OfGitRestore })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitRestore })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitRestore })
	function command.no_progress() return made({ "--no-progress" }, {}) end
	--: is_function(command.no_progress, {  }, { OfGitRestore })
	function command.ours() return made({ "--ours" }, {}) end
	--: is_function(command.ours, {  }, { OfGitRestore })
	function command.theirs() return made({ "--theirs" }, {}) end
	--: is_function(command.theirs, {  }, { OfGitRestore })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfGitRestore })
	function command.conflict(value) return made({ "--conflict=" .. words.text(value) }, {  }) end
	--: is_function(command.conflict, { String }, { OfGitRestore })
	function command.ignore_unmerged() return made({ "--ignore-unmerged" }, {}) end
	--: is_function(command.ignore_unmerged, {  }, { OfGitRestore })
	function command.ignore_skip_worktree_bits() return made({ "--ignore-skip-worktree-bits" }, {}) end
	--: is_function(command.ignore_skip_worktree_bits, {  }, { OfGitRestore })
	function command.recurse_submodules() return made({ "--recurse-submodules" }, {}) end
	--: is_function(command.recurse_submodules, {  }, { OfGitRestore })
	function command.no_recurse_submodules() return made({ "--no-recurse-submodules" }, {}) end
	--: is_function(command.no_recurse_submodules, {  }, { OfGitRestore })
	function command.overlay() return made({ "--overlay" }, {}) end
	--: is_function(command.overlay, {  }, { OfGitRestore })
	function command.no_overlay() return made({ "--no-overlay" }, {}) end
	--: is_function(command.no_overlay, {  }, { OfGitRestore })
	function command.pathspec_from_file(value) return made({ "--pathspec-from-file=" .. value.path }, { value }) end
	--: is_function(command.pathspec_from_file, { Place }, { OfGitRestore })
	function command.pathspec_file_nul() return made({ "--pathspec-file-nul" }, {}) end
	--: is_function(command.pathspec_file_nul, {  }, { OfGitRestore })
	M.restore = command
end

--: OfGitRevList = { is = "git rev-list", words = List(String), places = List(Place) }
--: extends(OfGitRevList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git rev-list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRevList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "rev-list" }, list)
	 end
	--: is_function(command.call, { List(OfGitRevList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRevList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRevList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRevList })
	function command.max_count(value) return made({ "--max-count=" .. words.number(value) }, {  }) end
	--: is_function(command.max_count, { Number }, { OfGitRevList })
	function command.max_count_oldest(value) return made({ "--max-count-oldest=" .. words.number(value) }, {  }) end
	--: is_function(command.max_count_oldest, { Number }, { OfGitRevList })
	function command.skip(value) return made({ "--skip=" .. words.number(value) }, {  }) end
	--: is_function(command.skip, { Number }, { OfGitRevList })
	function command.since(value) return made({ "--since=" .. words.text(value) }, {  }) end
	--: is_function(command.since, { String }, { OfGitRevList })
	function command.after(value) return made({ "--after=" .. words.text(value) }, {  }) end
	--: is_function(command.after, { String }, { OfGitRevList })
	function command.since_as_filter(value) return made({ "--since-as-filter=" .. words.text(value) }, {  }) end
	--: is_function(command.since_as_filter, { String }, { OfGitRevList })
	function command.until_(value) return made({ "--until=" .. words.text(value) }, {  }) end
	--: is_function(command.until_, { String }, { OfGitRevList })
	function command.before(value) return made({ "--before=" .. words.text(value) }, {  }) end
	--: is_function(command.before, { String }, { OfGitRevList })
	function command.max_age(value) return made({ "--max-age=" .. words.text(value) }, {  }) end
	--: is_function(command.max_age, { String }, { OfGitRevList })
	function command.min_age(value) return made({ "--min-age=" .. words.text(value) }, {  }) end
	--: is_function(command.min_age, { String }, { OfGitRevList })
	function command.author(value) return made({ "--author=" .. words.text(value) }, {  }) end
	--: is_function(command.author, { String }, { OfGitRevList })
	function command.committer(value) return made({ "--committer=" .. words.text(value) }, {  }) end
	--: is_function(command.committer, { String }, { OfGitRevList })
	function command.grep_reflog(value) return made({ "--grep-reflog=" .. words.text(value) }, {  }) end
	--: is_function(command.grep_reflog, { String }, { OfGitRevList })
	function command.grep(value) return made({ "--grep=" .. words.text(value) }, {  }) end
	--: is_function(command.grep, { String }, { OfGitRevList })
	function command.all_match() return made({ "--all-match" }, {}) end
	--: is_function(command.all_match, {  }, { OfGitRevList })
	function command.invert_grep() return made({ "--invert-grep" }, {}) end
	--: is_function(command.invert_grep, {  }, { OfGitRevList })
	function command.regexp_ignore_case() return made({ "--regexp-ignore-case" }, {}) end
	--: is_function(command.regexp_ignore_case, {  }, { OfGitRevList })
	function command.basic_regexp() return made({ "--basic-regexp" }, {}) end
	--: is_function(command.basic_regexp, {  }, { OfGitRevList })
	function command.extended_regexp() return made({ "--extended-regexp" }, {}) end
	--: is_function(command.extended_regexp, {  }, { OfGitRevList })
	function command.fixed_strings() return made({ "--fixed-strings" }, {}) end
	--: is_function(command.fixed_strings, {  }, { OfGitRevList })
	function command.perl_regexp() return made({ "--perl-regexp" }, {}) end
	--: is_function(command.perl_regexp, {  }, { OfGitRevList })
	function command.remove_empty() return made({ "--remove-empty" }, {}) end
	--: is_function(command.remove_empty, {  }, { OfGitRevList })
	function command.merges() return made({ "--merges" }, {}) end
	--: is_function(command.merges, {  }, { OfGitRevList })
	function command.no_merges() return made({ "--no-merges" }, {}) end
	--: is_function(command.no_merges, {  }, { OfGitRevList })
	function command.min_parents(value) return made({ "--min-parents=" .. words.number(value) }, {  }) end
	--: is_function(command.min_parents, { Number }, { OfGitRevList })
	function command.max_parents(value) return made({ "--max-parents=" .. words.number(value) }, {  }) end
	--: is_function(command.max_parents, { Number }, { OfGitRevList })
	function command.no_min_parents() return made({ "--no-min-parents" }, {}) end
	--: is_function(command.no_min_parents, {  }, { OfGitRevList })
	function command.no_max_parents() return made({ "--no-max-parents" }, {}) end
	--: is_function(command.no_max_parents, {  }, { OfGitRevList })
	function command.first_parent() return made({ "--first-parent" }, {}) end
	--: is_function(command.first_parent, {  }, { OfGitRevList })
	function command.exclude_first_parent_only() return made({ "--exclude-first-parent-only" }, {}) end
	--: is_function(command.exclude_first_parent_only, {  }, { OfGitRevList })
	function command.maximal_only() return made({ "--maximal-only" }, {}) end
	--: is_function(command.maximal_only, {  }, { OfGitRevList })
	function command.not_() return made({ "--not" }, {}) end
	--: is_function(command.not_, {  }, { OfGitRevList })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitRevList })
	function command.branches(value) if value then return made({ "--branches=" .. words.text(value) }, {  }) end return made({ "--branches" }, {}) end
	--: is_function(command.branches, { Optional(String) }, { OfGitRevList })
	function command.tags(value) if value then return made({ "--tags=" .. words.text(value) }, {  }) end return made({ "--tags" }, {}) end
	--: is_function(command.tags, { Optional(String) }, { OfGitRevList })
	function command.remotes(value) if value then return made({ "--remotes=" .. words.text(value) }, {  }) end return made({ "--remotes" }, {}) end
	--: is_function(command.remotes, { Optional(String) }, { OfGitRevList })
	function command.glob(value) return made({ "--glob=" .. words.text(value) }, {  }) end
	--: is_function(command.glob, { String }, { OfGitRevList })
	function command.exclude(value) return made({ "--exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfGitRevList })
	function command.exclude_hidden(value) return made({ "--exclude-hidden=" .. value }, {  }) end
	--: is_function(command.exclude_hidden, { OneOf("fetch", "receive", "uploadpack") }, { OfGitRevList })
	function command.reflog() return made({ "--reflog" }, {}) end
	--: is_function(command.reflog, {  }, { OfGitRevList })
	function command.alternate_refs() return made({ "--alternate-refs" }, {}) end
	--: is_function(command.alternate_refs, {  }, { OfGitRevList })
	function command.single_worktree() return made({ "--single-worktree" }, {}) end
	--: is_function(command.single_worktree, {  }, { OfGitRevList })
	function command.ignore_missing() return made({ "--ignore-missing" }, {}) end
	--: is_function(command.ignore_missing, {  }, { OfGitRevList })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitRevList })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitRevList })
	function command.disk_usage() return made({ "--disk-usage" }, {}) end
	--: is_function(command.disk_usage, {  }, { OfGitRevList })
	function command.disk_usage_(value) return made({ "--disk-usage=" .. words.text(value) }, {  }) end
	--: is_function(command.disk_usage_, { String }, { OfGitRevList })
	function command.cherry_mark() return made({ "--cherry-mark" }, {}) end
	--: is_function(command.cherry_mark, {  }, { OfGitRevList })
	function command.cherry_pick() return made({ "--cherry-pick" }, {}) end
	--: is_function(command.cherry_pick, {  }, { OfGitRevList })
	function command.left_only() return made({ "--left-only" }, {}) end
	--: is_function(command.left_only, {  }, { OfGitRevList })
	function command.right_only() return made({ "--right-only" }, {}) end
	--: is_function(command.right_only, {  }, { OfGitRevList })
	function command.cherry() return made({ "--cherry" }, {}) end
	--: is_function(command.cherry, {  }, { OfGitRevList })
	function command.walk_reflogs() return made({ "--walk-reflogs" }, {}) end
	--: is_function(command.walk_reflogs, {  }, { OfGitRevList })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfGitRevList })
	function command.boundary() return made({ "--boundary" }, {}) end
	--: is_function(command.boundary, {  }, { OfGitRevList })
	function command.use_bitmap_index() return made({ "--use-bitmap-index" }, {}) end
	--: is_function(command.use_bitmap_index, {  }, { OfGitRevList })
	function command.progress(value) return made({ "--progress=" .. words.text(value) }, {  }) end
	--: is_function(command.progress, { String }, { OfGitRevList })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitRevList })
	function command.simplify_by_decoration() return made({ "--simplify-by-decoration" }, {}) end
	--: is_function(command.simplify_by_decoration, {  }, { OfGitRevList })
	function command.show_pulls() return made({ "--show-pulls" }, {}) end
	--: is_function(command.show_pulls, {  }, { OfGitRevList })
	function command.full_history() return made({ "--full-history" }, {}) end
	--: is_function(command.full_history, {  }, { OfGitRevList })
	function command.dense() return made({ "--dense" }, {}) end
	--: is_function(command.dense, {  }, { OfGitRevList })
	function command.sparse() return made({ "--sparse" }, {}) end
	--: is_function(command.sparse, {  }, { OfGitRevList })
	function command.simplify_merges() return made({ "--simplify-merges" }, {}) end
	--: is_function(command.simplify_merges, {  }, { OfGitRevList })
	function command.ancestry_path(value) if value then return made({ "--ancestry-path=" .. words.text(value) }, {  }) end return made({ "--ancestry-path" }, {}) end
	--: is_function(command.ancestry_path, { Optional(String) }, { OfGitRevList })
	function command.bisect() return made({ "--bisect" }, {}) end
	--: is_function(command.bisect, {  }, { OfGitRevList })
	function command.bisect_vars() return made({ "--bisect-vars" }, {}) end
	--: is_function(command.bisect_vars, {  }, { OfGitRevList })
	function command.bisect_all() return made({ "--bisect-all" }, {}) end
	--: is_function(command.bisect_all, {  }, { OfGitRevList })
	function command.date_order() return made({ "--date-order" }, {}) end
	--: is_function(command.date_order, {  }, { OfGitRevList })
	function command.author_date_order() return made({ "--author-date-order" }, {}) end
	--: is_function(command.author_date_order, {  }, { OfGitRevList })
	function command.topo_order() return made({ "--topo-order" }, {}) end
	--: is_function(command.topo_order, {  }, { OfGitRevList })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfGitRevList })
	function command.objects() return made({ "--objects" }, {}) end
	--: is_function(command.objects, {  }, { OfGitRevList })
	function command.in_commit_order() return made({ "--in-commit-order" }, {}) end
	--: is_function(command.in_commit_order, {  }, { OfGitRevList })
	function command.objects_edge() return made({ "--objects-edge" }, {}) end
	--: is_function(command.objects_edge, {  }, { OfGitRevList })
	function command.objects_edge_aggressive() return made({ "--objects-edge-aggressive" }, {}) end
	--: is_function(command.objects_edge_aggressive, {  }, { OfGitRevList })
	function command.indexed_objects() return made({ "--indexed-objects" }, {}) end
	--: is_function(command.indexed_objects, {  }, { OfGitRevList })
	function command.unpacked() return made({ "--unpacked" }, {}) end
	--: is_function(command.unpacked, {  }, { OfGitRevList })
	function command.object_names() return made({ "--object-names" }, {}) end
	--: is_function(command.object_names, {  }, { OfGitRevList })
	function command.no_object_names() return made({ "--no-object-names" }, {}) end
	--: is_function(command.no_object_names, {  }, { OfGitRevList })
	function command.filter(value) return made({ "--filter=" .. words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfGitRevList })
	function command.no_filter() return made({ "--no-filter" }, {}) end
	--: is_function(command.no_filter, {  }, { OfGitRevList })
	function command.filter_provided_objects() return made({ "--filter-provided-objects" }, {}) end
	--: is_function(command.filter_provided_objects, {  }, { OfGitRevList })
	function command.filter_print_omitted() return made({ "--filter-print-omitted" }, {}) end
	--: is_function(command.filter_print_omitted, {  }, { OfGitRevList })
	function command.missing(value) return made({ "--missing=" .. words.text(value) }, {  }) end
	--: is_function(command.missing, { String }, { OfGitRevList })
	function command.missing_only() return made({ "--missing-only" }, {}) end
	--: is_function(command.missing_only, {  }, { OfGitRevList })
	function command.exclude_promisor_objects() return made({ "--exclude-promisor-objects" }, {}) end
	--: is_function(command.exclude_promisor_objects, {  }, { OfGitRevList })
	function command.no_walk(value) if value then return made({ "--no-walk=" .. value }, {  }) end return made({ "--no-walk" }, {}) end
	--: is_function(command.no_walk, { Optional(OneOf("sorted", "unsorted")) }, { OfGitRevList })
	function command.do_walk() return made({ "--do-walk" }, {}) end
	--: is_function(command.do_walk, {  }, { OfGitRevList })
	function command.pretty(value) if value then return made({ "--pretty=" .. words.text(value) }, {  }) end return made({ "--pretty" }, {}) end
	--: is_function(command.pretty, { Optional(String) }, { OfGitRevList })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfGitRevList })
	function command.abbrev_commit() return made({ "--abbrev-commit" }, {}) end
	--: is_function(command.abbrev_commit, {  }, { OfGitRevList })
	function command.no_abbrev_commit() return made({ "--no-abbrev-commit" }, {}) end
	--: is_function(command.no_abbrev_commit, {  }, { OfGitRevList })
	function command.oneline() return made({ "--oneline" }, {}) end
	--: is_function(command.oneline, {  }, { OfGitRevList })
	function command.encoding(value) return made({ "--encoding=" .. words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfGitRevList })
	function command.expand_tabs(value) return made({ "--expand-tabs=" .. words.number(value) }, {  }) end
	--: is_function(command.expand_tabs, { Number }, { OfGitRevList })
	function command.expand_tabs_() return made({ "--expand-tabs" }, {}) end
	--: is_function(command.expand_tabs_, {  }, { OfGitRevList })
	function command.no_expand_tabs() return made({ "--no-expand-tabs" }, {}) end
	--: is_function(command.no_expand_tabs, {  }, { OfGitRevList })
	function command.show_signature() return made({ "--show-signature" }, {}) end
	--: is_function(command.show_signature, {  }, { OfGitRevList })
	function command.relative_date() return made({ "--relative-date" }, {}) end
	--: is_function(command.relative_date, {  }, { OfGitRevList })
	function command.date(value) return made({ "--date=" .. words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfGitRevList })
	function command.header() return made({ "--header" }, {}) end
	--: is_function(command.header, {  }, { OfGitRevList })
	function command.no_commit_header() return made({ "--no-commit-header" }, {}) end
	--: is_function(command.no_commit_header, {  }, { OfGitRevList })
	function command.commit_header() return made({ "--commit-header" }, {}) end
	--: is_function(command.commit_header, {  }, { OfGitRevList })
	function command.parents() return made({ "--parents" }, {}) end
	--: is_function(command.parents, {  }, { OfGitRevList })
	function command.children() return made({ "--children" }, {}) end
	--: is_function(command.children, {  }, { OfGitRevList })
	function command.timestamp() return made({ "--timestamp" }, {}) end
	--: is_function(command.timestamp, {  }, { OfGitRevList })
	function command.left_right() return made({ "--left-right" }, {}) end
	--: is_function(command.left_right, {  }, { OfGitRevList })
	function command.graph() return made({ "--graph" }, {}) end
	--: is_function(command.graph, {  }, { OfGitRevList })
	function command.show_linear_break(value) if value then return made({ "--show-linear-break=" .. words.text(value) }, {  }) end return made({ "--show-linear-break" }, {}) end
	--: is_function(command.show_linear_break, { Optional(String) }, { OfGitRevList })
	function command.graph_lane_limit(value) return made({ "--graph-lane-limit=" .. words.number(value) }, {  }) end
	--: is_function(command.graph_lane_limit, { Number }, { OfGitRevList })
	function command.no_graph_indent() return made({ "--no-graph-indent" }, {}) end
	--: is_function(command.no_graph_indent, {  }, { OfGitRevList })
	function command.graph_indent() return made({ "--graph-indent" }, {}) end
	--: is_function(command.graph_indent, {  }, { OfGitRevList })
	function command.count() return made({ "--count" }, {}) end
	--: is_function(command.count, {  }, { OfGitRevList })
	M.rev_list = command
end

--: OfGitRevParse = { is = "git rev-parse", words = List(String), places = List(Place) }
--: extends(OfGitRevParse, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git rev-parse", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRevParse })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "rev-parse" }, list)
	 end
	--: is_function(command.call, { List(OfGitRevParse) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRevParse })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRevParse })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRevParse })
	function command.parseopt() return made({ "--parseopt" }, {}) end
	--: is_function(command.parseopt, {  }, { OfGitRevParse })
	function command.sq_quote() return made({ "--sq-quote" }, {}) end
	--: is_function(command.sq_quote, {  }, { OfGitRevParse })
	function command.keep_dashdash() return made({ "--keep-dashdash" }, {}) end
	--: is_function(command.keep_dashdash, {  }, { OfGitRevParse })
	function command.stop_at_non_option() return made({ "--stop-at-non-option" }, {}) end
	--: is_function(command.stop_at_non_option, {  }, { OfGitRevParse })
	function command.stuck_long() return made({ "--stuck-long" }, {}) end
	--: is_function(command.stuck_long, {  }, { OfGitRevParse })
	function command.revs_only() return made({ "--revs-only" }, {}) end
	--: is_function(command.revs_only, {  }, { OfGitRevParse })
	function command.no_revs() return made({ "--no-revs" }, {}) end
	--: is_function(command.no_revs, {  }, { OfGitRevParse })
	function command.flags() return made({ "--flags" }, {}) end
	--: is_function(command.flags, {  }, { OfGitRevParse })
	function command.no_flags() return made({ "--no-flags" }, {}) end
	--: is_function(command.no_flags, {  }, { OfGitRevParse })
	function command.default(value) return made({ "--default", words.text(value) }, {  }) end
	--: is_function(command.default, { String }, { OfGitRevParse })
	function command.prefix(value) return made({ "--prefix", words.text(value) }, {  }) end
	--: is_function(command.prefix, { String }, { OfGitRevParse })
	function command.verify() return made({ "--verify" }, {}) end
	--: is_function(command.verify, {  }, { OfGitRevParse })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitRevParse })
	function command.sq() return made({ "--sq" }, {}) end
	--: is_function(command.sq, {  }, { OfGitRevParse })
	function command.short(value) if value then return made({ "--short=" .. words.text(value) }, {  }) end return made({ "--short" }, {}) end
	--: is_function(command.short, { Optional(String) }, { OfGitRevParse })
	function command.not_() return made({ "--not" }, {}) end
	--: is_function(command.not_, {  }, { OfGitRevParse })
	function command.abbrev_ref(value) if value then return made({ "--abbrev-ref=" .. value }, {  }) end return made({ "--abbrev-ref" }, {}) end
	--: is_function(command.abbrev_ref, { Optional(OneOf("strict", "loose")) }, { OfGitRevParse })
	function command.symbolic() return made({ "--symbolic" }, {}) end
	--: is_function(command.symbolic, {  }, { OfGitRevParse })
	function command.symbolic_full_name() return made({ "--symbolic-full-name" }, {}) end
	--: is_function(command.symbolic_full_name, {  }, { OfGitRevParse })
	function command.output_object_format(value) return made({ "--output-object-format=" .. value }, {  }) end
	--: is_function(command.output_object_format, { OneOf("sha1", "sha256", "storage") }, { OfGitRevParse })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitRevParse })
	function command.branches(value) if value then return made({ "--branches=" .. words.text(value) }, {  }) end return made({ "--branches" }, {}) end
	--: is_function(command.branches, { Optional(String) }, { OfGitRevParse })
	function command.tags(value) if value then return made({ "--tags=" .. words.text(value) }, {  }) end return made({ "--tags" }, {}) end
	--: is_function(command.tags, { Optional(String) }, { OfGitRevParse })
	function command.remotes(value) if value then return made({ "--remotes=" .. words.text(value) }, {  }) end return made({ "--remotes" }, {}) end
	--: is_function(command.remotes, { Optional(String) }, { OfGitRevParse })
	function command.glob(value) return made({ "--glob=" .. words.text(value) }, {  }) end
	--: is_function(command.glob, { String }, { OfGitRevParse })
	function command.exclude(value) return made({ "--exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfGitRevParse })
	function command.exclude_hidden(value) return made({ "--exclude-hidden=" .. value }, {  }) end
	--: is_function(command.exclude_hidden, { OneOf("fetch", "receive", "uploadpack") }, { OfGitRevParse })
	function command.disambiguate(value) return made({ "--disambiguate=" .. words.text(value) }, {  }) end
	--: is_function(command.disambiguate, { String }, { OfGitRevParse })
	function command.local_env_vars() return made({ "--local-env-vars" }, {}) end
	--: is_function(command.local_env_vars, {  }, { OfGitRevParse })
	function command.path_format(value) return made({ "--path-format=" .. value }, {  }) end
	--: is_function(command.path_format, { OneOf("absolute", "relative") }, { OfGitRevParse })
	function command.git_dir() return made({ "--git-dir" }, {}) end
	--: is_function(command.git_dir, {  }, { OfGitRevParse })
	function command.git_common_dir() return made({ "--git-common-dir" }, {}) end
	--: is_function(command.git_common_dir, {  }, { OfGitRevParse })
	function command.resolve_git_dir(value) return made({ "--resolve-git-dir", value.path }, { value }) end
	--: is_function(command.resolve_git_dir, { Place }, { OfGitRevParse })
	function command.git_path(value) return made({ "--git-path", value.path }, { value }) end
	--: is_function(command.git_path, { Place }, { OfGitRevParse })
	function command.show_toplevel() return made({ "--show-toplevel" }, {}) end
	--: is_function(command.show_toplevel, {  }, { OfGitRevParse })
	function command.show_superproject_working_tree() return made({ "--show-superproject-working-tree" }, {}) end
	--: is_function(command.show_superproject_working_tree, {  }, { OfGitRevParse })
	function command.shared_index_path() return made({ "--shared-index-path" }, {}) end
	--: is_function(command.shared_index_path, {  }, { OfGitRevParse })
	function command.absolute_git_dir() return made({ "--absolute-git-dir" }, {}) end
	--: is_function(command.absolute_git_dir, {  }, { OfGitRevParse })
	function command.is_inside_git_dir() return made({ "--is-inside-git-dir" }, {}) end
	--: is_function(command.is_inside_git_dir, {  }, { OfGitRevParse })
	function command.is_inside_work_tree() return made({ "--is-inside-work-tree" }, {}) end
	--: is_function(command.is_inside_work_tree, {  }, { OfGitRevParse })
	function command.is_bare_repository() return made({ "--is-bare-repository" }, {}) end
	--: is_function(command.is_bare_repository, {  }, { OfGitRevParse })
	function command.is_shallow_repository() return made({ "--is-shallow-repository" }, {}) end
	--: is_function(command.is_shallow_repository, {  }, { OfGitRevParse })
	function command.show_cdup() return made({ "--show-cdup" }, {}) end
	--: is_function(command.show_cdup, {  }, { OfGitRevParse })
	function command.show_prefix() return made({ "--show-prefix" }, {}) end
	--: is_function(command.show_prefix, {  }, { OfGitRevParse })
	function command.show_object_format(value) if value then return made({ "--show-object-format=" .. value }, {  }) end return made({ "--show-object-format" }, {}) end
	--: is_function(command.show_object_format, { Optional(OneOf("storage", "input", "output", "compat")) }, { OfGitRevParse })
	function command.show_ref_format() return made({ "--show-ref-format" }, {}) end
	--: is_function(command.show_ref_format, {  }, { OfGitRevParse })
	function command.since(value) return made({ "--since=" .. words.text(value) }, {  }) end
	--: is_function(command.since, { String }, { OfGitRevParse })
	function command.after(value) return made({ "--after=" .. words.text(value) }, {  }) end
	--: is_function(command.after, { String }, { OfGitRevParse })
	function command.until_(value) return made({ "--until=" .. words.text(value) }, {  }) end
	--: is_function(command.until_, { String }, { OfGitRevParse })
	function command.before(value) return made({ "--before=" .. words.text(value) }, {  }) end
	--: is_function(command.before, { String }, { OfGitRevParse })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfGitRevParse })
	function command.foo() return made({ "--foo" }, {}) end
	--: is_function(command.foo, {  }, { OfGitRevParse })
	function command.no_foo() return made({ "--no-foo" }, {}) end
	--: is_function(command.no_foo, {  }, { OfGitRevParse })
	function command.bar(value) return made({ "--bar", words.text(value) }, {  }) end
	--: is_function(command.bar, { String }, { OfGitRevParse })
	function command.no_bar() return made({ "--no-bar" }, {}) end
	--: is_function(command.no_bar, {  }, { OfGitRevParse })
	function command.baz(value) return made({ "--baz", words.text(value) }, {  }) end
	--: is_function(command.baz, { String }, { OfGitRevParse })
	function command.no_baz() return made({ "--no-baz" }, {}) end
	--: is_function(command.no_baz, {  }, { OfGitRevParse })
	function command.qux(value) if value then return made({ "--qux=" .. value.path }, { value }) end return made({ "--qux" }, {}) end
	--: is_function(command.qux, { Optional(Place) }, { OfGitRevParse })
	function command.no_qux() return made({ "--no-qux" }, {}) end
	--: is_function(command.no_qux, {  }, { OfGitRevParse })
	function command.C(value) if value then return made({ "-C" .. words.text(value) }, {  }) end return made({ "-C" }, {}) end
	--: is_function(command.C, { Optional(String) }, { OfGitRevParse })
	M.rev_parse = command
end

--: OfGitRevert = { is = "git revert", words = List(String), places = List(Place) }
--: extends(OfGitRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git revert", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRevert })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "revert" }, list)
	 end
	--: is_function(command.call, { List(OfGitRevert) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRevert })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRevert })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRevert })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfGitRevert })
	function command.mainline(value) return made({ "--mainline", words.number(value) }, {  }) end
	--: is_function(command.mainline, { Number }, { OfGitRevert })
	function command.no_edit() return made({ "--no-edit" }, {}) end
	--: is_function(command.no_edit, {  }, { OfGitRevert })
	function command.cleanup(value) return made({ "--cleanup=" .. words.text(value) }, {  }) end
	--: is_function(command.cleanup, { String }, { OfGitRevert })
	function command.no_commit() return made({ "--no-commit" }, {}) end
	--: is_function(command.no_commit, {  }, { OfGitRevert })
	function command.gpg_sign(value) if value then return made({ "--gpg-sign=" .. words.text(value) }, {  }) end return made({ "--gpg-sign" }, {}) end
	--: is_function(command.gpg_sign, { Optional(String) }, { OfGitRevert })
	function command.no_gpg_sign() return made({ "--no-gpg-sign" }, {}) end
	--: is_function(command.no_gpg_sign, {  }, { OfGitRevert })
	function command.signoff() return made({ "--signoff" }, {}) end
	--: is_function(command.signoff, {  }, { OfGitRevert })
	function command.strategy(value) return made({ "--strategy=" .. words.text(value) }, {  }) end
	--: is_function(command.strategy, { String }, { OfGitRevert })
	function command.strategy_option(value) return made({ "--strategy-option=" .. words.text(value) }, {  }) end
	--: is_function(command.strategy_option, { String }, { OfGitRevert })
	function command.rerere_autoupdate() return made({ "--rerere-autoupdate" }, {}) end
	--: is_function(command.rerere_autoupdate, {  }, { OfGitRevert })
	function command.no_rerere_autoupdate() return made({ "--no-rerere-autoupdate" }, {}) end
	--: is_function(command.no_rerere_autoupdate, {  }, { OfGitRevert })
	function command.reference() return made({ "--reference" }, {}) end
	--: is_function(command.reference, {  }, { OfGitRevert })
	function command.continue() return made({ "--continue" }, {}) end
	--: is_function(command.continue, {  }, { OfGitRevert })
	function command.skip() return made({ "--skip" }, {}) end
	--: is_function(command.skip, {  }, { OfGitRevert })
	function command.quit() return made({ "--quit" }, {}) end
	--: is_function(command.quit, {  }, { OfGitRevert })
	function command.abort() return made({ "--abort" }, {}) end
	--: is_function(command.abort, {  }, { OfGitRevert })
	M.revert = command
end

--: OfGitRm = { is = "git rm", words = List(String), places = List(Place) }
--: extends(OfGitRm, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git rm", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitRm })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "rm" }, list)
	 end
	--: is_function(command.call, { List(OfGitRm) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitRm })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitRm })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitRm })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitRm })
	function command.force_() return made({ "--force" }, {}) end
	--: is_function(command.force_, {  }, { OfGitRm })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitRm })
	function command.r() return made({ "-r" }, {}) end
	--: is_function(command.r, {  }, { OfGitRm })
	function command.cached() return made({ "--cached" }, {}) end
	--: is_function(command.cached, {  }, { OfGitRm })
	function command.ignore_unmatch() return made({ "--ignore-unmatch" }, {}) end
	--: is_function(command.ignore_unmatch, {  }, { OfGitRm })
	function command.sparse() return made({ "--sparse" }, {}) end
	--: is_function(command.sparse, {  }, { OfGitRm })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitRm })
	function command.pathspec_from_file(value) return made({ "--pathspec-from-file=" .. value.path }, { value }) end
	--: is_function(command.pathspec_from_file, { Place }, { OfGitRm })
	function command.pathspec_file_nul() return made({ "--pathspec-file-nul" }, {}) end
	--: is_function(command.pathspec_file_nul, {  }, { OfGitRm })
	M.rm = command
end

--: OfGitSendEmail = { is = "git send-email", words = List(String), places = List(Place) }
--: extends(OfGitSendEmail, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git send-email", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSendEmail })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "send-email" }, list)
	 end
	--: is_function(command.call, { List(OfGitSendEmail) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSendEmail })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSendEmail })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSendEmail })
	function command.annotate() return made({ "--annotate" }, {}) end
	--: is_function(command.annotate, {  }, { OfGitSendEmail })
	function command.bcc(value) return made({ "--bcc=" .. words.text(value) }, {  }) end
	--: is_function(command.bcc, { String }, { OfGitSendEmail })
	function command.cc(value) return made({ "--cc=" .. words.text(value) }, {  }) end
	--: is_function(command.cc, { String }, { OfGitSendEmail })
	function command.compose() return made({ "--compose" }, {}) end
	--: is_function(command.compose, {  }, { OfGitSendEmail })
	function command.from(value) return made({ "--from=" .. words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfGitSendEmail })
	function command.reply_to(value) return made({ "--reply-to=" .. words.text(value) }, {  }) end
	--: is_function(command.reply_to, { String }, { OfGitSendEmail })
	function command.in_reply_to(value) return made({ "--in-reply-to=" .. words.text(value) }, {  }) end
	--: is_function(command.in_reply_to, { String }, { OfGitSendEmail })
	function command.outlook_id_fix() return made({ "--outlook-id-fix" }, {}) end
	--: is_function(command.outlook_id_fix, {  }, { OfGitSendEmail })
	function command.no_outlook_id_fix() return made({ "--no-outlook-id-fix" }, {}) end
	--: is_function(command.no_outlook_id_fix, {  }, { OfGitSendEmail })
	function command.subject(value) return made({ "--subject=" .. words.text(value) }, {  }) end
	--: is_function(command.subject, { String }, { OfGitSendEmail })
	function command.to(value) return made({ "--to=" .. words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfGitSendEmail })
	function command._8bit_encoding(value) return made({ "--8bit-encoding=" .. words.text(value) }, {  }) end
	--: is_function(command._8bit_encoding, { String }, { OfGitSendEmail })
	function command.compose_encoding(value) return made({ "--compose-encoding=" .. words.text(value) }, {  }) end
	--: is_function(command.compose_encoding, { String }, { OfGitSendEmail })
	function command.transfer_encoding(value) return made({ "--transfer-encoding=" .. value }, {  }) end
	--: is_function(command.transfer_encoding, { OneOf("7bit", "8bit", "quoted-printable", "base64", "auto") }, { OfGitSendEmail })
	function command.xmailer() return made({ "--xmailer" }, {}) end
	--: is_function(command.xmailer, {  }, { OfGitSendEmail })
	function command.no_xmailer() return made({ "--no-xmailer" }, {}) end
	--: is_function(command.no_xmailer, {  }, { OfGitSendEmail })
	function command.envelope_sender(value) return made({ "--envelope-sender=" .. words.text(value) }, {  }) end
	--: is_function(command.envelope_sender, { String }, { OfGitSendEmail })
	function command.sendmail_cmd(value) return made({ "--sendmail-cmd=" .. words.text(value) }, {  }) end
	--: is_function(command.sendmail_cmd, { String }, { OfGitSendEmail })
	function command.smtp_encryption(value) return made({ "--smtp-encryption=" .. words.text(value) }, {  }) end
	--: is_function(command.smtp_encryption, { String }, { OfGitSendEmail })
	function command.smtp_domain(value) return made({ "--smtp-domain=" .. words.text(value) }, {  }) end
	--: is_function(command.smtp_domain, { String }, { OfGitSendEmail })
	function command.smtp_auth(value) return made({ "--smtp-auth=" .. words.text(value) }, {  }) end
	--: is_function(command.smtp_auth, { String }, { OfGitSendEmail })
	function command.smtp_pass(value) if value then return made({ "--smtp-pass=" .. words.text(value) }, {  }) end return made({ "--smtp-pass" }, {}) end
	--: is_function(command.smtp_pass, { Optional(String) }, { OfGitSendEmail })
	function command.no_smtp_auth() return made({ "--no-smtp-auth" }, {}) end
	--: is_function(command.no_smtp_auth, {  }, { OfGitSendEmail })
	function command.smtp_server(value) return made({ "--smtp-server=" .. words.text(value) }, {  }) end
	--: is_function(command.smtp_server, { String }, { OfGitSendEmail })
	function command.smtp_server_port(value) return made({ "--smtp-server-port=" .. words.text(value) }, {  }) end
	--: is_function(command.smtp_server_port, { String }, { OfGitSendEmail })
	function command.smtp_server_option(value) return made({ "--smtp-server-option=" .. words.text(value) }, {  }) end
	--: is_function(command.smtp_server_option, { String }, { OfGitSendEmail })
	function command.smtp_ssl() return made({ "--smtp-ssl" }, {}) end
	--: is_function(command.smtp_ssl, {  }, { OfGitSendEmail })
	function command.smtp_ssl_cert_path(value) return made({ "--smtp-ssl-cert-path", value.path }, { value }) end
	--: is_function(command.smtp_ssl_cert_path, { Place }, { OfGitSendEmail })
	function command.smtp_ssl_client_cert(value) return made({ "--smtp-ssl-client-cert", value.path }, { value }) end
	--: is_function(command.smtp_ssl_client_cert, { Place }, { OfGitSendEmail })
	function command.smtp_ssl_client_key(value) return made({ "--smtp-ssl-client-key", value.path }, { value }) end
	--: is_function(command.smtp_ssl_client_key, { Place }, { OfGitSendEmail })
	function command.smtp_user(value) return made({ "--smtp-user=" .. words.text(value) }, {  }) end
	--: is_function(command.smtp_user, { String }, { OfGitSendEmail })
	function command.smtp_debug(value) return made({ "--smtp-debug=" .. words.text(value) }, {  }) end
	--: is_function(command.smtp_debug, { String }, { OfGitSendEmail })
	function command.imap_sent_folder(value) return made({ "--imap-sent-folder=" .. value.path }, { value }) end
	--: is_function(command.imap_sent_folder, { Place }, { OfGitSendEmail })
	function command.use_imap_only() return made({ "--use-imap-only" }, {}) end
	--: is_function(command.use_imap_only, {  }, { OfGitSendEmail })
	function command.no_use_imap_only() return made({ "--no-use-imap-only" }, {}) end
	--: is_function(command.no_use_imap_only, {  }, { OfGitSendEmail })
	function command.batch_size(value) return made({ "--batch-size=" .. words.number(value) }, {  }) end
	--: is_function(command.batch_size, { Number }, { OfGitSendEmail })
	function command.relogin_delay(value) return made({ "--relogin-delay=" .. words.number(value) }, {  }) end
	--: is_function(command.relogin_delay, { Number }, { OfGitSendEmail })
	function command.no_to() return made({ "--no-to" }, {}) end
	--: is_function(command.no_to, {  }, { OfGitSendEmail })
	function command.no_cc() return made({ "--no-cc" }, {}) end
	--: is_function(command.no_cc, {  }, { OfGitSendEmail })
	function command.no_bcc() return made({ "--no-bcc" }, {}) end
	--: is_function(command.no_bcc, {  }, { OfGitSendEmail })
	function command.no_identity() return made({ "--no-identity" }, {}) end
	--: is_function(command.no_identity, {  }, { OfGitSendEmail })
	function command.to_cmd(value) return made({ "--to-cmd=" .. words.text(value) }, {  }) end
	--: is_function(command.to_cmd, { String }, { OfGitSendEmail })
	function command.cc_cmd(value) return made({ "--cc-cmd=" .. words.text(value) }, {  }) end
	--: is_function(command.cc_cmd, { String }, { OfGitSendEmail })
	function command.header_cmd(value) return made({ "--header-cmd=" .. words.text(value) }, {  }) end
	--: is_function(command.header_cmd, { String }, { OfGitSendEmail })
	function command.no_header_cmd() return made({ "--no-header-cmd" }, {}) end
	--: is_function(command.no_header_cmd, {  }, { OfGitSendEmail })
	function command.chain_reply_to() return made({ "--chain-reply-to" }, {}) end
	--: is_function(command.chain_reply_to, {  }, { OfGitSendEmail })
	function command.no_chain_reply_to() return made({ "--no-chain-reply-to" }, {}) end
	--: is_function(command.no_chain_reply_to, {  }, { OfGitSendEmail })
	function command.identity(value) return made({ "--identity=" .. words.text(value) }, {  }) end
	--: is_function(command.identity, { String }, { OfGitSendEmail })
	function command.signed_off_by_cc() return made({ "--signed-off-by-cc" }, {}) end
	--: is_function(command.signed_off_by_cc, {  }, { OfGitSendEmail })
	function command.no_signed_off_by_cc() return made({ "--no-signed-off-by-cc" }, {}) end
	--: is_function(command.no_signed_off_by_cc, {  }, { OfGitSendEmail })
	function command.cc_cover() return made({ "--cc-cover" }, {}) end
	--: is_function(command.cc_cover, {  }, { OfGitSendEmail })
	function command.no_cc_cover() return made({ "--no-cc-cover" }, {}) end
	--: is_function(command.no_cc_cover, {  }, { OfGitSendEmail })
	function command.to_cover() return made({ "--to-cover" }, {}) end
	--: is_function(command.to_cover, {  }, { OfGitSendEmail })
	function command.no_to_cover() return made({ "--no-to-cover" }, {}) end
	--: is_function(command.no_to_cover, {  }, { OfGitSendEmail })
	function command.suppress_cc(value) return made({ "--suppress-cc=" .. words.text(value) }, {  }) end
	--: is_function(command.suppress_cc, { String }, { OfGitSendEmail })
	function command.suppress_from() return made({ "--suppress-from" }, {}) end
	--: is_function(command.suppress_from, {  }, { OfGitSendEmail })
	function command.no_suppress_from() return made({ "--no-suppress-from" }, {}) end
	--: is_function(command.no_suppress_from, {  }, { OfGitSendEmail })
	function command.thread() return made({ "--thread" }, {}) end
	--: is_function(command.thread, {  }, { OfGitSendEmail })
	function command.no_thread() return made({ "--no-thread" }, {}) end
	--: is_function(command.no_thread, {  }, { OfGitSendEmail })
	function command.mailmap() return made({ "--mailmap" }, {}) end
	--: is_function(command.mailmap, {  }, { OfGitSendEmail })
	function command.no_mailmap() return made({ "--no-mailmap" }, {}) end
	--: is_function(command.no_mailmap, {  }, { OfGitSendEmail })
	function command.confirm(value) return made({ "--confirm=" .. words.text(value) }, {  }) end
	--: is_function(command.confirm, { String }, { OfGitSendEmail })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitSendEmail })
	function command.format_patch() return made({ "--format-patch" }, {}) end
	--: is_function(command.format_patch, {  }, { OfGitSendEmail })
	function command.no_format_patch() return made({ "--no-format-patch" }, {}) end
	--: is_function(command.no_format_patch, {  }, { OfGitSendEmail })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitSendEmail })
	function command.validate() return made({ "--validate" }, {}) end
	--: is_function(command.validate, {  }, { OfGitSendEmail })
	function command.no_validate() return made({ "--no-validate" }, {}) end
	--: is_function(command.no_validate, {  }, { OfGitSendEmail })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitSendEmail })
	function command.dump_aliases() return made({ "--dump-aliases" }, {}) end
	--: is_function(command.dump_aliases, {  }, { OfGitSendEmail })
	function command.translate_aliases() return made({ "--translate-aliases" }, {}) end
	--: is_function(command.translate_aliases, {  }, { OfGitSendEmail })
	M.send_email = command
end

--: OfGitSendPack = { is = "git send-pack", words = List(String), places = List(Place) }
--: extends(OfGitSendPack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git send-pack", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSendPack })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "send-pack" }, list)
	 end
	--: is_function(command.call, { List(OfGitSendPack) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSendPack })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSendPack })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSendPack })
	function command.mirror() return made({ "--mirror" }, {}) end
	--: is_function(command.mirror, {  }, { OfGitSendPack })
	function command.receive_pack(value) return made({ "--receive-pack=" .. words.text(value) }, {  }) end
	--: is_function(command.receive_pack, { String }, { OfGitSendPack })
	function command.exec(value) return made({ "--exec=" .. words.text(value) }, {  }) end
	--: is_function(command.exec, { String }, { OfGitSendPack })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitSendPack })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitSendPack })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitSendPack })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitSendPack })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitSendPack })
	function command.thin() return made({ "--thin" }, {}) end
	--: is_function(command.thin, {  }, { OfGitSendPack })
	function command.atomic() return made({ "--atomic" }, {}) end
	--: is_function(command.atomic, {  }, { OfGitSendPack })
	function command.signed() return made({ "--signed" }, {}) end
	--: is_function(command.signed, {  }, { OfGitSendPack })
	function command.no_signed() return made({ "--no-signed" }, {}) end
	--: is_function(command.no_signed, {  }, { OfGitSendPack })
	function command.signed_(value) return made({ "--signed=" .. value }, {  }) end
	--: is_function(command.signed_, { OneOf("true", "false", "if-asked") }, { OfGitSendPack })
	function command.push_option(value) return made({ "--push-option=" .. words.text(value) }, {  }) end
	--: is_function(command.push_option, { String }, { OfGitSendPack })
	M.send_pack = command
end

--: OfGitShortlog = { is = "git shortlog", words = List(String), places = List(Place) }
--: extends(OfGitShortlog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git shortlog", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitShortlog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "shortlog" }, list)
	 end
	--: is_function(command.call, { List(OfGitShortlog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitShortlog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitShortlog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitShortlog })
	function command.pretty(value) return made({ "--pretty=" .. words.text(value) }, {  }) end
	--: is_function(command.pretty, { String }, { OfGitShortlog })
	function command.numbered() return made({ "--numbered" }, {}) end
	--: is_function(command.numbered, {  }, { OfGitShortlog })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfGitShortlog })
	function command.email() return made({ "--email" }, {}) end
	--: is_function(command.email, {  }, { OfGitShortlog })
	function command.format(value) if value then return made({ "--format=" .. words.text(value) }, {  }) end return made({ "--format" }, {}) end
	--: is_function(command.format, { Optional(String) }, { OfGitShortlog })
	function command.date(value) return made({ "--date=" .. words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfGitShortlog })
	function command.group(value) return made({ "--group=" .. words.text(value) }, {  }) end
	--: is_function(command.group, { String }, { OfGitShortlog })
	function command.committer() return made({ "--committer" }, {}) end
	--: is_function(command.committer, {  }, { OfGitShortlog })
	function command.w(value) if value then return made({ "-w" .. words.text(value) }, {  }) end return made({ "-w" }, {}) end
	--: is_function(command.w, { Optional(String) }, { OfGitShortlog })
	function command.max_count(value) return made({ "--max-count=" .. words.number(value) }, {  }) end
	--: is_function(command.max_count, { Number }, { OfGitShortlog })
	function command.max_count_oldest(value) return made({ "--max-count-oldest=" .. words.number(value) }, {  }) end
	--: is_function(command.max_count_oldest, { Number }, { OfGitShortlog })
	function command.skip(value) return made({ "--skip=" .. words.number(value) }, {  }) end
	--: is_function(command.skip, { Number }, { OfGitShortlog })
	function command.since(value) return made({ "--since=" .. words.text(value) }, {  }) end
	--: is_function(command.since, { String }, { OfGitShortlog })
	function command.after(value) return made({ "--after=" .. words.text(value) }, {  }) end
	--: is_function(command.after, { String }, { OfGitShortlog })
	function command.since_as_filter(value) return made({ "--since-as-filter=" .. words.text(value) }, {  }) end
	--: is_function(command.since_as_filter, { String }, { OfGitShortlog })
	function command.until_(value) return made({ "--until=" .. words.text(value) }, {  }) end
	--: is_function(command.until_, { String }, { OfGitShortlog })
	function command.before(value) return made({ "--before=" .. words.text(value) }, {  }) end
	--: is_function(command.before, { String }, { OfGitShortlog })
	function command.author(value) return made({ "--author=" .. words.text(value) }, {  }) end
	--: is_function(command.author, { String }, { OfGitShortlog })
	function command.committer_(value) return made({ "--committer=" .. words.text(value) }, {  }) end
	--: is_function(command.committer_, { String }, { OfGitShortlog })
	function command.grep_reflog(value) return made({ "--grep-reflog=" .. words.text(value) }, {  }) end
	--: is_function(command.grep_reflog, { String }, { OfGitShortlog })
	function command.grep(value) return made({ "--grep=" .. words.text(value) }, {  }) end
	--: is_function(command.grep, { String }, { OfGitShortlog })
	function command.all_match() return made({ "--all-match" }, {}) end
	--: is_function(command.all_match, {  }, { OfGitShortlog })
	function command.invert_grep() return made({ "--invert-grep" }, {}) end
	--: is_function(command.invert_grep, {  }, { OfGitShortlog })
	function command.regexp_ignore_case() return made({ "--regexp-ignore-case" }, {}) end
	--: is_function(command.regexp_ignore_case, {  }, { OfGitShortlog })
	function command.basic_regexp() return made({ "--basic-regexp" }, {}) end
	--: is_function(command.basic_regexp, {  }, { OfGitShortlog })
	function command.extended_regexp() return made({ "--extended-regexp" }, {}) end
	--: is_function(command.extended_regexp, {  }, { OfGitShortlog })
	function command.fixed_strings() return made({ "--fixed-strings" }, {}) end
	--: is_function(command.fixed_strings, {  }, { OfGitShortlog })
	function command.perl_regexp() return made({ "--perl-regexp" }, {}) end
	--: is_function(command.perl_regexp, {  }, { OfGitShortlog })
	function command.remove_empty() return made({ "--remove-empty" }, {}) end
	--: is_function(command.remove_empty, {  }, { OfGitShortlog })
	function command.merges() return made({ "--merges" }, {}) end
	--: is_function(command.merges, {  }, { OfGitShortlog })
	function command.no_merges() return made({ "--no-merges" }, {}) end
	--: is_function(command.no_merges, {  }, { OfGitShortlog })
	function command.min_parents(value) return made({ "--min-parents=" .. words.number(value) }, {  }) end
	--: is_function(command.min_parents, { Number }, { OfGitShortlog })
	function command.max_parents(value) return made({ "--max-parents=" .. words.number(value) }, {  }) end
	--: is_function(command.max_parents, { Number }, { OfGitShortlog })
	function command.no_min_parents() return made({ "--no-min-parents" }, {}) end
	--: is_function(command.no_min_parents, {  }, { OfGitShortlog })
	function command.no_max_parents() return made({ "--no-max-parents" }, {}) end
	--: is_function(command.no_max_parents, {  }, { OfGitShortlog })
	function command.first_parent() return made({ "--first-parent" }, {}) end
	--: is_function(command.first_parent, {  }, { OfGitShortlog })
	function command.exclude_first_parent_only() return made({ "--exclude-first-parent-only" }, {}) end
	--: is_function(command.exclude_first_parent_only, {  }, { OfGitShortlog })
	function command.maximal_only() return made({ "--maximal-only" }, {}) end
	--: is_function(command.maximal_only, {  }, { OfGitShortlog })
	function command.not_() return made({ "--not" }, {}) end
	--: is_function(command.not_, {  }, { OfGitShortlog })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitShortlog })
	function command.branches(value) if value then return made({ "--branches=" .. words.text(value) }, {  }) end return made({ "--branches" }, {}) end
	--: is_function(command.branches, { Optional(String) }, { OfGitShortlog })
	function command.tags(value) if value then return made({ "--tags=" .. words.text(value) }, {  }) end return made({ "--tags" }, {}) end
	--: is_function(command.tags, { Optional(String) }, { OfGitShortlog })
	function command.remotes(value) if value then return made({ "--remotes=" .. words.text(value) }, {  }) end return made({ "--remotes" }, {}) end
	--: is_function(command.remotes, { Optional(String) }, { OfGitShortlog })
	function command.glob(value) return made({ "--glob=" .. words.text(value) }, {  }) end
	--: is_function(command.glob, { String }, { OfGitShortlog })
	function command.exclude(value) return made({ "--exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfGitShortlog })
	function command.exclude_hidden(value) return made({ "--exclude-hidden=" .. value }, {  }) end
	--: is_function(command.exclude_hidden, { OneOf("fetch", "receive", "uploadpack") }, { OfGitShortlog })
	function command.reflog() return made({ "--reflog" }, {}) end
	--: is_function(command.reflog, {  }, { OfGitShortlog })
	function command.alternate_refs() return made({ "--alternate-refs" }, {}) end
	--: is_function(command.alternate_refs, {  }, { OfGitShortlog })
	function command.single_worktree() return made({ "--single-worktree" }, {}) end
	--: is_function(command.single_worktree, {  }, { OfGitShortlog })
	function command.ignore_missing() return made({ "--ignore-missing" }, {}) end
	--: is_function(command.ignore_missing, {  }, { OfGitShortlog })
	function command.bisect() return made({ "--bisect" }, {}) end
	--: is_function(command.bisect, {  }, { OfGitShortlog })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitShortlog })
	function command.cherry_mark() return made({ "--cherry-mark" }, {}) end
	--: is_function(command.cherry_mark, {  }, { OfGitShortlog })
	function command.cherry_pick() return made({ "--cherry-pick" }, {}) end
	--: is_function(command.cherry_pick, {  }, { OfGitShortlog })
	function command.left_only() return made({ "--left-only" }, {}) end
	--: is_function(command.left_only, {  }, { OfGitShortlog })
	function command.right_only() return made({ "--right-only" }, {}) end
	--: is_function(command.right_only, {  }, { OfGitShortlog })
	function command.cherry() return made({ "--cherry" }, {}) end
	--: is_function(command.cherry, {  }, { OfGitShortlog })
	function command.walk_reflogs() return made({ "--walk-reflogs" }, {}) end
	--: is_function(command.walk_reflogs, {  }, { OfGitShortlog })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfGitShortlog })
	function command.boundary() return made({ "--boundary" }, {}) end
	--: is_function(command.boundary, {  }, { OfGitShortlog })
	function command.simplify_by_decoration() return made({ "--simplify-by-decoration" }, {}) end
	--: is_function(command.simplify_by_decoration, {  }, { OfGitShortlog })
	function command.show_pulls() return made({ "--show-pulls" }, {}) end
	--: is_function(command.show_pulls, {  }, { OfGitShortlog })
	function command.full_history() return made({ "--full-history" }, {}) end
	--: is_function(command.full_history, {  }, { OfGitShortlog })
	function command.dense() return made({ "--dense" }, {}) end
	--: is_function(command.dense, {  }, { OfGitShortlog })
	function command.sparse() return made({ "--sparse" }, {}) end
	--: is_function(command.sparse, {  }, { OfGitShortlog })
	function command.simplify_merges() return made({ "--simplify-merges" }, {}) end
	--: is_function(command.simplify_merges, {  }, { OfGitShortlog })
	function command.ancestry_path(value) if value then return made({ "--ancestry-path=" .. words.text(value) }, {  }) end return made({ "--ancestry-path" }, {}) end
	--: is_function(command.ancestry_path, { Optional(String) }, { OfGitShortlog })
	M.shortlog = command
end

--: OfGitShow = { is = "git show", words = List(String), places = List(Place) }
--: extends(OfGitShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git show", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitShow })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "show" }, list)
	 end
	--: is_function(command.call, { List(OfGitShow) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitShow })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitShow })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitShow })
	function command.pretty(value) if value then return made({ "--pretty=" .. words.text(value) }, {  }) end return made({ "--pretty" }, {}) end
	--: is_function(command.pretty, { Optional(String) }, { OfGitShow })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfGitShow })
	function command.abbrev_commit() return made({ "--abbrev-commit" }, {}) end
	--: is_function(command.abbrev_commit, {  }, { OfGitShow })
	function command.no_abbrev_commit() return made({ "--no-abbrev-commit" }, {}) end
	--: is_function(command.no_abbrev_commit, {  }, { OfGitShow })
	function command.oneline() return made({ "--oneline" }, {}) end
	--: is_function(command.oneline, {  }, { OfGitShow })
	function command.encoding(value) return made({ "--encoding=" .. words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfGitShow })
	function command.expand_tabs(value) return made({ "--expand-tabs=" .. words.number(value) }, {  }) end
	--: is_function(command.expand_tabs, { Number }, { OfGitShow })
	function command.expand_tabs_() return made({ "--expand-tabs" }, {}) end
	--: is_function(command.expand_tabs_, {  }, { OfGitShow })
	function command.no_expand_tabs() return made({ "--no-expand-tabs" }, {}) end
	--: is_function(command.no_expand_tabs, {  }, { OfGitShow })
	function command.notes(value) if value then return made({ "--notes=" .. words.text(value) }, {  }) end return made({ "--notes" }, {}) end
	--: is_function(command.notes, { Optional(String) }, { OfGitShow })
	function command.no_notes() return made({ "--no-notes" }, {}) end
	--: is_function(command.no_notes, {  }, { OfGitShow })
	function command.show_notes_by_default() return made({ "--show-notes-by-default" }, {}) end
	--: is_function(command.show_notes_by_default, {  }, { OfGitShow })
	function command.show_notes(value) if value then return made({ "--show-notes=" .. words.text(value) }, {  }) end return made({ "--show-notes" }, {}) end
	--: is_function(command.show_notes, { Optional(String) }, { OfGitShow })
	function command.standard_notes() return made({ "--standard-notes" }, {}) end
	--: is_function(command.standard_notes, {  }, { OfGitShow })
	function command.no_standard_notes() return made({ "--no-standard-notes" }, {}) end
	--: is_function(command.no_standard_notes, {  }, { OfGitShow })
	function command.show_signature() return made({ "--show-signature" }, {}) end
	--: is_function(command.show_signature, {  }, { OfGitShow })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitShow })
	function command.no_patch() return made({ "--no-patch" }, {}) end
	--: is_function(command.no_patch, {  }, { OfGitShow })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfGitShow })
	function command.c() return made({ "-c" }, {}) end
	--: is_function(command.c, {  }, { OfGitShow })
	function command.cc() return made({ "--cc" }, {}) end
	--: is_function(command.cc, {  }, { OfGitShow })
	function command.dd() return made({ "--dd" }, {}) end
	--: is_function(command.dd, {  }, { OfGitShow })
	function command.remerge_diff() return made({ "--remerge-diff" }, {}) end
	--: is_function(command.remerge_diff, {  }, { OfGitShow })
	function command.no_diff_merges() return made({ "--no-diff-merges" }, {}) end
	--: is_function(command.no_diff_merges, {  }, { OfGitShow })
	function command.diff_merges(value) return made({ "--diff-merges=" .. words.text(value) }, {  }) end
	--: is_function(command.diff_merges, { String }, { OfGitShow })
	function command.combined_all_paths() return made({ "--combined-all-paths" }, {}) end
	--: is_function(command.combined_all_paths, {  }, { OfGitShow })
	function command.unified(value) return made({ "--unified=" .. words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfGitShow })
	function command.output(value) return made({ "--output=" .. value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfGitShow })
	function command.output_indicator_new(value) return made({ "--output-indicator-new=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_new, { String }, { OfGitShow })
	function command.output_indicator_old(value) return made({ "--output-indicator-old=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_old, { String }, { OfGitShow })
	function command.output_indicator_context(value) return made({ "--output-indicator-context=" .. words.text(value) }, {  }) end
	--: is_function(command.output_indicator_context, { String }, { OfGitShow })
	function command.raw_() return made({ "--raw" }, {}) end
	--: is_function(command.raw_, {  }, { OfGitShow })
	function command.patch_with_raw() return made({ "--patch-with-raw" }, {}) end
	--: is_function(command.patch_with_raw, {  }, { OfGitShow })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfGitShow })
	function command.indent_heuristic() return made({ "--indent-heuristic" }, {}) end
	--: is_function(command.indent_heuristic, {  }, { OfGitShow })
	function command.no_indent_heuristic() return made({ "--no-indent-heuristic" }, {}) end
	--: is_function(command.no_indent_heuristic, {  }, { OfGitShow })
	function command.minimal() return made({ "--minimal" }, {}) end
	--: is_function(command.minimal, {  }, { OfGitShow })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfGitShow })
	function command.histogram() return made({ "--histogram" }, {}) end
	--: is_function(command.histogram, {  }, { OfGitShow })
	function command.anchored(value) return made({ "--anchored=" .. words.text(value) }, {  }) end
	--: is_function(command.anchored, { String }, { OfGitShow })
	function command.diff_algorithm(value) return made({ "--diff-algorithm=" .. value }, {  }) end
	--: is_function(command.diff_algorithm, { OneOf("patience", "minimal", "histogram", "myers") }, { OfGitShow })
	function command.stat(value) if value then return made({ "--stat=" .. words.text(value) }, {  }) end return made({ "--stat" }, {}) end
	--: is_function(command.stat, { Optional(String) }, { OfGitShow })
	function command.compact_summary() return made({ "--compact-summary" }, {}) end
	--: is_function(command.compact_summary, {  }, { OfGitShow })
	function command.numstat() return made({ "--numstat" }, {}) end
	--: is_function(command.numstat, {  }, { OfGitShow })
	function command.shortstat() return made({ "--shortstat" }, {}) end
	--: is_function(command.shortstat, {  }, { OfGitShow })
	function command.dirstat(value) if value then return made({ "--dirstat=" .. words.text(value) }, {  }) end return made({ "--dirstat" }, {}) end
	--: is_function(command.dirstat, { Optional(String) }, { OfGitShow })
	function command.cumulative() return made({ "--cumulative" }, {}) end
	--: is_function(command.cumulative, {  }, { OfGitShow })
	function command.dirstat_by_file(value) if value then return made({ "--dirstat-by-file=" .. words.text(value) }, {  }) end return made({ "--dirstat-by-file" }, {}) end
	--: is_function(command.dirstat_by_file, { Optional(String) }, { OfGitShow })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfGitShow })
	function command.patch_with_stat() return made({ "--patch-with-stat" }, {}) end
	--: is_function(command.patch_with_stat, {  }, { OfGitShow })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitShow })
	function command.name_only() return made({ "--name-only" }, {}) end
	--: is_function(command.name_only, {  }, { OfGitShow })
	function command.name_status() return made({ "--name-status" }, {}) end
	--: is_function(command.name_status, {  }, { OfGitShow })
	function command.submodule(value) if value then return made({ "--submodule=" .. words.text(value) }, {  }) end return made({ "--submodule" }, {}) end
	--: is_function(command.submodule, { Optional(String) }, { OfGitShow })
	function command.color(value) if value then return made({ "--color=" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfGitShow })
	function command.no_color() return made({ "--no-color" }, {}) end
	--: is_function(command.no_color, {  }, { OfGitShow })
	function command.color_moved(value) if value then return made({ "--color-moved=" .. words.text(value) }, {  }) end return made({ "--color-moved" }, {}) end
	--: is_function(command.color_moved, { Optional(String) }, { OfGitShow })
	function command.no_color_moved() return made({ "--no-color-moved" }, {}) end
	--: is_function(command.no_color_moved, {  }, { OfGitShow })
	function command.color_moved_ws(value) return made({ "--color-moved-ws=" .. words.text(value) }, {  }) end
	--: is_function(command.color_moved_ws, { String }, { OfGitShow })
	function command.no_color_moved_ws() return made({ "--no-color-moved-ws" }, {}) end
	--: is_function(command.no_color_moved_ws, {  }, { OfGitShow })
	function command.word_diff(value) if value then return made({ "--word-diff=" .. words.text(value) }, {  }) end return made({ "--word-diff" }, {}) end
	--: is_function(command.word_diff, { Optional(String) }, { OfGitShow })
	function command.word_diff_regex(value) return made({ "--word-diff-regex=" .. words.text(value) }, {  }) end
	--: is_function(command.word_diff_regex, { String }, { OfGitShow })
	function command.color_words(value) if value then return made({ "--color-words=" .. words.text(value) }, {  }) end return made({ "--color-words" }, {}) end
	--: is_function(command.color_words, { Optional(String) }, { OfGitShow })
	function command.no_renames() return made({ "--no-renames" }, {}) end
	--: is_function(command.no_renames, {  }, { OfGitShow })
	function command.rename_empty() return made({ "--rename-empty" }, {}) end
	--: is_function(command.rename_empty, {  }, { OfGitShow })
	function command.no_rename_empty() return made({ "--no-rename-empty" }, {}) end
	--: is_function(command.no_rename_empty, {  }, { OfGitShow })
	function command.check() return made({ "--check" }, {}) end
	--: is_function(command.check, {  }, { OfGitShow })
	function command.ws_error_highlight(value) return made({ "--ws-error-highlight=" .. words.text(value) }, {  }) end
	--: is_function(command.ws_error_highlight, { String }, { OfGitShow })
	function command.full_index() return made({ "--full-index" }, {}) end
	--: is_function(command.full_index, {  }, { OfGitShow })
	function command.binary() return made({ "--binary" }, {}) end
	--: is_function(command.binary, {  }, { OfGitShow })
	function command.abbrev(value) if value then return made({ "--abbrev=" .. words.number(value) }, {  }) end return made({ "--abbrev" }, {}) end
	--: is_function(command.abbrev, { Optional(Number) }, { OfGitShow })
	function command.break_rewrites(value) if value then return made({ "--break-rewrites=" .. words.text(value) }, {  }) end return made({ "--break-rewrites" }, {}) end
	--: is_function(command.break_rewrites, { Optional(String) }, { OfGitShow })
	function command.find_renames(value) if value then return made({ "--find-renames=" .. words.number(value) }, {  }) end return made({ "--find-renames" }, {}) end
	--: is_function(command.find_renames, { Optional(Number) }, { OfGitShow })
	function command.find_copies(value) if value then return made({ "--find-copies=" .. words.number(value) }, {  }) end return made({ "--find-copies" }, {}) end
	--: is_function(command.find_copies, { Optional(Number) }, { OfGitShow })
	function command.find_copies_harder() return made({ "--find-copies-harder" }, {}) end
	--: is_function(command.find_copies_harder, {  }, { OfGitShow })
	function command.irreversible_delete() return made({ "--irreversible-delete" }, {}) end
	--: is_function(command.irreversible_delete, {  }, { OfGitShow })
	function command.l(value) return made({ "-l" .. words.number(value) }, {  }) end
	--: is_function(command.l, { Number }, { OfGitShow })
	function command.diff_filter(value) if value then return made({ "--diff-filter=" .. words.text(value) }, {  }) end return made({ "--diff-filter" }, {}) end
	--: is_function(command.diff_filter, { Optional(String) }, { OfGitShow })
	function command.S(value) return made({ "-S" .. words.text(value) }, {  }) end
	--: is_function(command.S, { String }, { OfGitShow })
	function command.G(value) return made({ "-G" .. words.text(value) }, {  }) end
	--: is_function(command.G, { String }, { OfGitShow })
	function command.find_object(value) return made({ "--find-object=" .. words.text(value) }, {  }) end
	--: is_function(command.find_object, { String }, { OfGitShow })
	function command.pickaxe_all() return made({ "--pickaxe-all" }, {}) end
	--: is_function(command.pickaxe_all, {  }, { OfGitShow })
	function command.pickaxe_regex() return made({ "--pickaxe-regex" }, {}) end
	--: is_function(command.pickaxe_regex, {  }, { OfGitShow })
	function command.O(value) return made({ "-O" .. words.text(value) }, {  }) end
	--: is_function(command.O, { String }, { OfGitShow })
	function command.skip_to(value) return made({ "--skip-to=" .. value.path }, { value }) end
	--: is_function(command.skip_to, { Place }, { OfGitShow })
	function command.rotate_to(value) return made({ "--rotate-to=" .. value.path }, { value }) end
	--: is_function(command.rotate_to, { Place }, { OfGitShow })
	function command.R() return made({ "-R" }, {}) end
	--: is_function(command.R, {  }, { OfGitShow })
	function command.relative(value) if value then return made({ "--relative=" .. value.path }, { value }) end return made({ "--relative" }, {}) end
	--: is_function(command.relative, { Optional(Place) }, { OfGitShow })
	function command.no_relative() return made({ "--no-relative" }, {}) end
	--: is_function(command.no_relative, {  }, { OfGitShow })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfGitShow })
	function command.ignore_cr_at_eol() return made({ "--ignore-cr-at-eol" }, {}) end
	--: is_function(command.ignore_cr_at_eol, {  }, { OfGitShow })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfGitShow })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfGitShow })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfGitShow })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfGitShow })
	function command.ignore_matching_lines(value) return made({ "--ignore-matching-lines=" .. words.text(value) }, {  }) end
	--: is_function(command.ignore_matching_lines, { String }, { OfGitShow })
	function command.inter_hunk_context(value) return made({ "--inter-hunk-context=" .. words.number(value) }, {  }) end
	--: is_function(command.inter_hunk_context, { Number }, { OfGitShow })
	function command.function_context() return made({ "--function-context" }, {}) end
	--: is_function(command.function_context, {  }, { OfGitShow })
	function command.ext_diff() return made({ "--ext-diff" }, {}) end
	--: is_function(command.ext_diff, {  }, { OfGitShow })
	function command.no_ext_diff() return made({ "--no-ext-diff" }, {}) end
	--: is_function(command.no_ext_diff, {  }, { OfGitShow })
	function command.textconv() return made({ "--textconv" }, {}) end
	--: is_function(command.textconv, {  }, { OfGitShow })
	function command.no_textconv() return made({ "--no-textconv" }, {}) end
	--: is_function(command.no_textconv, {  }, { OfGitShow })
	function command.ignore_submodules(value) if value then return made({ "--ignore-submodules=" .. value }, {  }) end return made({ "--ignore-submodules" }, {}) end
	--: is_function(command.ignore_submodules, { Optional(OneOf("none", "untracked", "dirty", "all")) }, { OfGitShow })
	function command.src_prefix(value) return made({ "--src-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.src_prefix, { String }, { OfGitShow })
	function command.dst_prefix(value) return made({ "--dst-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.dst_prefix, { String }, { OfGitShow })
	function command.no_prefix() return made({ "--no-prefix" }, {}) end
	--: is_function(command.no_prefix, {  }, { OfGitShow })
	function command.default_prefix() return made({ "--default-prefix" }, {}) end
	--: is_function(command.default_prefix, {  }, { OfGitShow })
	function command.line_prefix(value) return made({ "--line-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.line_prefix, { String }, { OfGitShow })
	function command.ita_invisible_in_index() return made({ "--ita-invisible-in-index" }, {}) end
	--: is_function(command.ita_invisible_in_index, {  }, { OfGitShow })
	function command.max_depth(value) return made({ "--max-depth=" .. words.text(value) }, {  }) end
	--: is_function(command.max_depth, { String }, { OfGitShow })
	M.show = command
end

--: OfGitShowBranch = { is = "git show-branch", words = List(String), places = List(Place) }
--: extends(OfGitShowBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git show-branch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitShowBranch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "show-branch" }, list)
	 end
	--: is_function(command.call, { List(OfGitShowBranch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitShowBranch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitShowBranch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitShowBranch })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitShowBranch })
	function command.remotes() return made({ "--remotes" }, {}) end
	--: is_function(command.remotes, {  }, { OfGitShowBranch })
	function command.reflog() return made({ "--reflog" }, {}) end
	--: is_function(command.reflog, {  }, { OfGitShowBranch })
	function command.remotes_() return made({ "--remotes" }, {}) end
	--: is_function(command.remotes_, {  }, { OfGitShowBranch })
	function command.all_() return made({ "--all" }, {}) end
	--: is_function(command.all_, {  }, { OfGitShowBranch })
	function command.current() return made({ "--current" }, {}) end
	--: is_function(command.current, {  }, { OfGitShowBranch })
	function command.topo_order() return made({ "--topo-order" }, {}) end
	--: is_function(command.topo_order, {  }, { OfGitShowBranch })
	function command.date_order() return made({ "--date-order" }, {}) end
	--: is_function(command.date_order, {  }, { OfGitShowBranch })
	function command.sparse() return made({ "--sparse" }, {}) end
	--: is_function(command.sparse, {  }, { OfGitShowBranch })
	function command.more(value) return made({ "--more=" .. words.number(value) }, {  }) end
	--: is_function(command.more, { Number }, { OfGitShowBranch })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfGitShowBranch })
	function command.merge_base() return made({ "--merge-base" }, {}) end
	--: is_function(command.merge_base, {  }, { OfGitShowBranch })
	function command.independent() return made({ "--independent" }, {}) end
	--: is_function(command.independent, {  }, { OfGitShowBranch })
	function command.no_name() return made({ "--no-name" }, {}) end
	--: is_function(command.no_name, {  }, { OfGitShowBranch })
	function command.sha1_name() return made({ "--sha1-name" }, {}) end
	--: is_function(command.sha1_name, {  }, { OfGitShowBranch })
	function command.topics() return made({ "--topics" }, {}) end
	--: is_function(command.topics, {  }, { OfGitShowBranch })
	function command.reflog_(value) if value then return made({ "--reflog=" .. words.text(value) }, {  }) end return made({ "--reflog" }, {}) end
	--: is_function(command.reflog_, { Optional(String) }, { OfGitShowBranch })
	function command.color(value) if value then return made({ "--color=" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfGitShowBranch })
	function command.no_color() return made({ "--no-color" }, {}) end
	--: is_function(command.no_color, {  }, { OfGitShowBranch })
	M.show_branch = command
end

--: OfGitShowIndex = { is = "git show-index", words = List(String), places = List(Place) }
--: extends(OfGitShowIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git show-index", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitShowIndex })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "show-index" }, list)
	 end
	--: is_function(command.call, { List(OfGitShowIndex) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitShowIndex })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitShowIndex })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitShowIndex })
	function command.object_format(value) return made({ "--object-format=" .. words.text(value) }, {  }) end
	--: is_function(command.object_format, { String }, { OfGitShowIndex })
	M.show_index = command
end

--: OfGitShowRef = { is = "git show-ref", words = List(String), places = List(Place) }
--: extends(OfGitShowRef, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git show-ref", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitShowRef })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "show-ref" }, list)
	 end
	--: is_function(command.call, { List(OfGitShowRef) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitShowRef })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitShowRef })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitShowRef })
	function command.dereference() return made({ "--dereference" }, {}) end
	--: is_function(command.dereference, {  }, { OfGitShowRef })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitShowRef })
	function command.head() return made({ "--head" }, {}) end
	--: is_function(command.head, {  }, { OfGitShowRef })
	function command.branches() return made({ "--branches" }, {}) end
	--: is_function(command.branches, {  }, { OfGitShowRef })
	function command.tags() return made({ "--tags" }, {}) end
	--: is_function(command.tags, {  }, { OfGitShowRef })
	function command.dereference_() return made({ "--dereference" }, {}) end
	--: is_function(command.dereference_, {  }, { OfGitShowRef })
	function command.hash(value) if value then return made({ "--hash=" .. words.number(value) }, {  }) end return made({ "--hash" }, {}) end
	--: is_function(command.hash, { Optional(Number) }, { OfGitShowRef })
	function command.verify() return made({ "--verify" }, {}) end
	--: is_function(command.verify, {  }, { OfGitShowRef })
	function command.exists() return made({ "--exists" }, {}) end
	--: is_function(command.exists, {  }, { OfGitShowRef })
	function command.abbrev(value) if value then return made({ "--abbrev=" .. words.number(value) }, {  }) end return made({ "--abbrev" }, {}) end
	--: is_function(command.abbrev, { Optional(Number) }, { OfGitShowRef })
	function command.quiet_() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet_, {  }, { OfGitShowRef })
	function command.exclude_existing(value) if value then return made({ "--exclude-existing=" .. words.text(value) }, {  }) end return made({ "--exclude-existing" }, {}) end
	--: is_function(command.exclude_existing, { Optional(String) }, { OfGitShowRef })
	M.show_ref = command
end

--: OfGitSparseCheckout = { is = "git sparse-checkout", words = List(String), places = List(Place) }
--: extends(OfGitSparseCheckout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git sparse-checkout", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSparseCheckout })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "sparse-checkout" }, list)
	 end
	--: is_function(command.call, { List(OfGitSparseCheckout) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSparseCheckout })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSparseCheckout })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSparseCheckout })
	M.sparse_checkout = command
end

--: OfGitSparseCheckoutAdd = { is = "git sparse-checkout add", words = List(String), places = List(Place) }
--: extends(OfGitSparseCheckoutAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git sparse-checkout add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSparseCheckoutAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "sparse-checkout", "add" }, list)
	 end
	--: is_function(command.call, { List(OfGitSparseCheckoutAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSparseCheckoutAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSparseCheckoutAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSparseCheckoutAdd })
	M.sparse_checkout_add = command
end

--: OfGitSparseCheckoutCheckRules = { is = "git sparse-checkout check-rules", words = List(String), places = List(Place) }
--: extends(OfGitSparseCheckoutCheckRules, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git sparse-checkout check-rules", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSparseCheckoutCheckRules })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "sparse-checkout", "check-rules" }, list)
	 end
	--: is_function(command.call, { List(OfGitSparseCheckoutCheckRules) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSparseCheckoutCheckRules })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSparseCheckoutCheckRules })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSparseCheckoutCheckRules })
	M.sparse_checkout_check_rules = command
end

--: OfGitSparseCheckoutClean = { is = "git sparse-checkout clean", words = List(String), places = List(Place) }
--: extends(OfGitSparseCheckoutClean, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git sparse-checkout clean", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSparseCheckoutClean })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "sparse-checkout", "clean" }, list)
	 end
	--: is_function(command.call, { List(OfGitSparseCheckoutClean) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSparseCheckoutClean })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSparseCheckoutClean })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSparseCheckoutClean })
	M.sparse_checkout_clean = command
end

--: OfGitSparseCheckoutDisable = { is = "git sparse-checkout disable", words = List(String), places = List(Place) }
--: extends(OfGitSparseCheckoutDisable, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git sparse-checkout disable", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSparseCheckoutDisable })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "sparse-checkout", "disable" }, list)
	 end
	--: is_function(command.call, { List(OfGitSparseCheckoutDisable) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSparseCheckoutDisable })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSparseCheckoutDisable })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSparseCheckoutDisable })
	M.sparse_checkout_disable = command
end

--: OfGitSparseCheckoutInit = { is = "git sparse-checkout init", words = List(String), places = List(Place) }
--: extends(OfGitSparseCheckoutInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git sparse-checkout init", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSparseCheckoutInit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "sparse-checkout", "init" }, list)
	 end
	--: is_function(command.call, { List(OfGitSparseCheckoutInit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSparseCheckoutInit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSparseCheckoutInit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSparseCheckoutInit })
	M.sparse_checkout_init = command
end

--: OfGitSparseCheckoutList = { is = "git sparse-checkout list", words = List(String), places = List(Place) }
--: extends(OfGitSparseCheckoutList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git sparse-checkout list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSparseCheckoutList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "sparse-checkout", "list" }, list)
	 end
	--: is_function(command.call, { List(OfGitSparseCheckoutList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSparseCheckoutList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSparseCheckoutList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSparseCheckoutList })
	M.sparse_checkout_list = command
end

--: OfGitSparseCheckoutReapply = { is = "git sparse-checkout reapply", words = List(String), places = List(Place) }
--: extends(OfGitSparseCheckoutReapply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git sparse-checkout reapply", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSparseCheckoutReapply })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "sparse-checkout", "reapply" }, list)
	 end
	--: is_function(command.call, { List(OfGitSparseCheckoutReapply) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSparseCheckoutReapply })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSparseCheckoutReapply })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSparseCheckoutReapply })
	M.sparse_checkout_reapply = command
end

--: OfGitSparseCheckoutSet = { is = "git sparse-checkout set", words = List(String), places = List(Place) }
--: extends(OfGitSparseCheckoutSet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git sparse-checkout set", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSparseCheckoutSet })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "sparse-checkout", "set" }, list)
	 end
	--: is_function(command.call, { List(OfGitSparseCheckoutSet) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSparseCheckoutSet })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSparseCheckoutSet })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSparseCheckoutSet })
	M.sparse_checkout_set = command
end

--: OfGitStage = { is = "git stage", words = List(String), places = List(Place) }
--: extends(OfGitStage, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git stage", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitStage })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "stage" }, list)
	 end
	--: is_function(command.call, { List(OfGitStage) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitStage })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitStage })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitStage })
	M.stage = command
end

--: OfGitStash = { is = "git stash", words = List(String), places = List(Place) }
--: extends(OfGitStash, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git stash", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitStash })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "stash" }, list)
	 end
	--: is_function(command.call, { List(OfGitStash) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitStash })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitStash })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitStash })
	function command.include_untracked() return made({ "--include-untracked" }, {}) end
	--: is_function(command.include_untracked, {  }, { OfGitStash })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitStash })
	function command.label_theirs(value) return made({ "--label-theirs=" .. words.text(value) }, {  }) end
	--: is_function(command.label_theirs, { String }, { OfGitStash })
	function command.label_base(value) return made({ "--label-base=" .. words.text(value) }, {  }) end
	--: is_function(command.label_base, { String }, { OfGitStash })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitStash })
	function command.staged() return made({ "--staged" }, {}) end
	--: is_function(command.staged, {  }, { OfGitStash })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfGitStash })
	function command.message() return made({ "--message" }, {}) end
	--: is_function(command.message, {  }, { OfGitStash })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitStash })
	function command.include_untracked_() return made({ "--include-untracked" }, {}) end
	--: is_function(command.include_untracked_, {  }, { OfGitStash })
	function command.no_include_untracked() return made({ "--no-include-untracked" }, {}) end
	--: is_function(command.no_include_untracked, {  }, { OfGitStash })
	function command.only_untracked() return made({ "--only-untracked" }, {}) end
	--: is_function(command.only_untracked, {  }, { OfGitStash })
	function command.index() return made({ "--index" }, {}) end
	--: is_function(command.index, {  }, { OfGitStash })
	function command.label_ours(value) return made({ "--label-ours=" .. words.text(value) }, {  }) end
	--: is_function(command.label_ours, { String }, { OfGitStash })
	function command.label_theirs_(value) return made({ "--label-theirs=" .. words.text(value) }, {  }) end
	--: is_function(command.label_theirs_, { String }, { OfGitStash })
	function command.label_base_(value) return made({ "--label-base=" .. words.text(value) }, {  }) end
	--: is_function(command.label_base_, { String }, { OfGitStash })
	function command.keep_index() return made({ "--keep-index" }, {}) end
	--: is_function(command.keep_index, {  }, { OfGitStash })
	function command.no_keep_index() return made({ "--no-keep-index" }, {}) end
	--: is_function(command.no_keep_index, {  }, { OfGitStash })
	function command.patch_() return made({ "--patch" }, {}) end
	--: is_function(command.patch_, {  }, { OfGitStash })
	function command.unified(value) return made({ "--unified=" .. words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfGitStash })
	function command.inter_hunk_context(value) return made({ "--inter-hunk-context=" .. words.number(value) }, {  }) end
	--: is_function(command.inter_hunk_context, { Number }, { OfGitStash })
	function command.staged_() return made({ "--staged" }, {}) end
	--: is_function(command.staged_, {  }, { OfGitStash })
	function command.pathspec_from_file(value) return made({ "--pathspec-from-file=" .. value.path }, { value }) end
	--: is_function(command.pathspec_from_file, { Place }, { OfGitStash })
	function command.pathspec_file_nul() return made({ "--pathspec-file-nul" }, {}) end
	--: is_function(command.pathspec_file_nul, {  }, { OfGitStash })
	function command.quiet_() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet_, {  }, { OfGitStash })
	function command.print() return made({ "--print" }, {}) end
	--: is_function(command.print, {  }, { OfGitStash })
	function command.to_ref(value) return made({ "--to-ref", words.text(value) }, {  }) end
	--: is_function(command.to_ref, { String }, { OfGitStash })
	M.stash = command
end

--: OfGitStashApply = { is = "git stash apply", words = List(String), places = List(Place) }
--: extends(OfGitStashApply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git stash apply", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitStashApply })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "stash", "apply" }, list)
	 end
	--: is_function(command.call, { List(OfGitStashApply) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitStashApply })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitStashApply })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitStashApply })
	function command.index() return made({ "--index" }, {}) end
	--: is_function(command.index, {  }, { OfGitStashApply })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGitStashApply })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitStashApply })
	M.stash_apply = command
end

--: OfGitStashBranch = { is = "git stash branch", words = List(String), places = List(Place) }
--: extends(OfGitStashBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git stash branch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitStashBranch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "stash", "branch" }, list)
	 end
	--: is_function(command.call, { List(OfGitStashBranch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitStashBranch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitStashBranch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitStashBranch })
	M.stash_branch = command
end

--: OfGitStashDrop = { is = "git stash drop", words = List(String), places = List(Place) }
--: extends(OfGitStashDrop, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git stash drop", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitStashDrop })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "stash", "drop" }, list)
	 end
	--: is_function(command.call, { List(OfGitStashDrop) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitStashDrop })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitStashDrop })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitStashDrop })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGitStashDrop })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitStashDrop })
	M.stash_drop = command
end

--: OfGitStashExport = { is = "git stash export", words = List(String), places = List(Place) }
--: extends(OfGitStashExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git stash export", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitStashExport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "stash", "export" }, list)
	 end
	--: is_function(command.call, { List(OfGitStashExport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitStashExport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitStashExport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitStashExport })
	function command.print() return made({ "--print" }, {}) end
	--: is_function(command.print, {  }, { OfGitStashExport })
	function command.to_ref(value) return made({ "--to-ref", words.text(value) }, {  }) end
	--: is_function(command.to_ref, { String }, { OfGitStashExport })
	M.stash_export = command
end

--: OfGitStashImport = { is = "git stash import", words = List(String), places = List(Place) }
--: extends(OfGitStashImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git stash import", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitStashImport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "stash", "import" }, list)
	 end
	--: is_function(command.call, { List(OfGitStashImport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitStashImport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitStashImport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitStashImport })
	M.stash_import = command
end

--: OfGitStashList = { is = "git stash list", words = List(String), places = List(Place) }
--: extends(OfGitStashList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git stash list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitStashList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "stash", "list" }, list)
	 end
	--: is_function(command.call, { List(OfGitStashList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitStashList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitStashList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitStashList })
	M.stash_list = command
end

--: OfGitStashPop = { is = "git stash pop", words = List(String), places = List(Place) }
--: extends(OfGitStashPop, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git stash pop", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitStashPop })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "stash", "pop" }, list)
	 end
	--: is_function(command.call, { List(OfGitStashPop) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitStashPop })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitStashPop })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitStashPop })
	function command.index() return made({ "--index" }, {}) end
	--: is_function(command.index, {  }, { OfGitStashPop })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGitStashPop })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitStashPop })
	M.stash_pop = command
end

--: OfGitStashPush = { is = "git stash push", words = List(String), places = List(Place) }
--: extends(OfGitStashPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git stash push", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitStashPush })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "stash", "push" }, list)
	 end
	--: is_function(command.call, { List(OfGitStashPush) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitStashPush })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitStashPush })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitStashPush })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfGitStashPush })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitStashPush })
	function command.S() return made({ "-S" }, {}) end
	--: is_function(command.S, {  }, { OfGitStashPush })
	function command.staged() return made({ "--staged" }, {}) end
	--: is_function(command.staged, {  }, { OfGitStashPush })
	function command.k() return made({ "-k" }, {}) end
	--: is_function(command.k, {  }, { OfGitStashPush })
	function command.u() return made({ "-u" }, {}) end
	--: is_function(command.u, {  }, { OfGitStashPush })
	function command.include_untracked() return made({ "--include-untracked" }, {}) end
	--: is_function(command.include_untracked, {  }, { OfGitStashPush })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGitStashPush })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitStashPush })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGitStashPush })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitStashPush })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfGitStashPush })
	function command.message() return made({ "--message" }, {}) end
	--: is_function(command.message, {  }, { OfGitStashPush })
	function command.pathspec_from_file(value) return made({ "--pathspec-from-file=" .. value.path }, { value }) end
	--: is_function(command.pathspec_from_file, { Place }, { OfGitStashPush })
	function command.pathspec_file_nul() return made({ "--pathspec-file-nul" }, {}) end
	--: is_function(command.pathspec_file_nul, {  }, { OfGitStashPush })
	M.stash_push = command
end

--: OfGitStashSave = { is = "git stash save", words = List(String), places = List(Place) }
--: extends(OfGitStashSave, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git stash save", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitStashSave })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "stash", "save" }, list)
	 end
	--: is_function(command.call, { List(OfGitStashSave) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitStashSave })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitStashSave })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitStashSave })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfGitStashSave })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfGitStashSave })
	function command.S() return made({ "-S" }, {}) end
	--: is_function(command.S, {  }, { OfGitStashSave })
	function command.staged() return made({ "--staged" }, {}) end
	--: is_function(command.staged, {  }, { OfGitStashSave })
	function command.k() return made({ "-k" }, {}) end
	--: is_function(command.k, {  }, { OfGitStashSave })
	function command.u() return made({ "-u" }, {}) end
	--: is_function(command.u, {  }, { OfGitStashSave })
	function command.include_untracked() return made({ "--include-untracked" }, {}) end
	--: is_function(command.include_untracked, {  }, { OfGitStashSave })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfGitStashSave })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitStashSave })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGitStashSave })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitStashSave })
	M.stash_save = command
end

--: OfGitStashShow = { is = "git stash show", words = List(String), places = List(Place) }
--: extends(OfGitStashShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git stash show", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitStashShow })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "stash", "show" }, list)
	 end
	--: is_function(command.call, { List(OfGitStashShow) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitStashShow })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitStashShow })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitStashShow })
	function command.u() return made({ "-u" }, {}) end
	--: is_function(command.u, {  }, { OfGitStashShow })
	function command.include_untracked() return made({ "--include-untracked" }, {}) end
	--: is_function(command.include_untracked, {  }, { OfGitStashShow })
	function command.only_untracked() return made({ "--only-untracked" }, {}) end
	--: is_function(command.only_untracked, {  }, { OfGitStashShow })
	M.stash_show = command
end

--: OfGitStatus = { is = "git status", words = List(String), places = List(Place) }
--: extends(OfGitStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git status", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitStatus })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "status" }, list)
	 end
	--: is_function(command.call, { List(OfGitStatus) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitStatus })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitStatus })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitStatus })
	function command.short() return made({ "--short" }, {}) end
	--: is_function(command.short, {  }, { OfGitStatus })
	function command.branch() return made({ "--branch" }, {}) end
	--: is_function(command.branch, {  }, { OfGitStatus })
	function command.show_stash() return made({ "--show-stash" }, {}) end
	--: is_function(command.show_stash, {  }, { OfGitStatus })
	function command.porcelain(value) if value then return made({ "--porcelain=" .. words.text(value) }, {  }) end return made({ "--porcelain" }, {}) end
	--: is_function(command.porcelain, { Optional(String) }, { OfGitStatus })
	function command.long() return made({ "--long" }, {}) end
	--: is_function(command.long, {  }, { OfGitStatus })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitStatus })
	function command.untracked_files(value) if value then return made({ "--untracked-files=" .. words.text(value) }, {  }) end return made({ "--untracked-files" }, {}) end
	--: is_function(command.untracked_files, { Optional(String) }, { OfGitStatus })
	function command.ignore_submodules(value) if value then return made({ "--ignore-submodules=" .. words.text(value) }, {  }) end return made({ "--ignore-submodules" }, {}) end
	--: is_function(command.ignore_submodules, { Optional(String) }, { OfGitStatus })
	function command.ignored(value) if value then return made({ "--ignored=" .. words.text(value) }, {  }) end return made({ "--ignored" }, {}) end
	--: is_function(command.ignored, { Optional(String) }, { OfGitStatus })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitStatus })
	function command.column(value) if value then return made({ "--column=" .. words.text(value) }, {  }) end return made({ "--column" }, {}) end
	--: is_function(command.column, { Optional(String) }, { OfGitStatus })
	function command.no_column() return made({ "--no-column" }, {}) end
	--: is_function(command.no_column, {  }, { OfGitStatus })
	function command.ahead_behind() return made({ "--ahead-behind" }, {}) end
	--: is_function(command.ahead_behind, {  }, { OfGitStatus })
	function command.no_ahead_behind() return made({ "--no-ahead-behind" }, {}) end
	--: is_function(command.no_ahead_behind, {  }, { OfGitStatus })
	function command.renames() return made({ "--renames" }, {}) end
	--: is_function(command.renames, {  }, { OfGitStatus })
	function command.no_renames() return made({ "--no-renames" }, {}) end
	--: is_function(command.no_renames, {  }, { OfGitStatus })
	function command.find_renames(value) if value then return made({ "--find-renames=" .. words.number(value) }, {  }) end return made({ "--find-renames" }, {}) end
	--: is_function(command.find_renames, { Optional(Number) }, { OfGitStatus })
	M.status = command
end

--: OfGitStripspace = { is = "git stripspace", words = List(String), places = List(Place) }
--: extends(OfGitStripspace, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git stripspace", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitStripspace })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "stripspace" }, list)
	 end
	--: is_function(command.call, { List(OfGitStripspace) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitStripspace })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitStripspace })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitStripspace })
	function command.strip_comments() return made({ "--strip-comments" }, {}) end
	--: is_function(command.strip_comments, {  }, { OfGitStripspace })
	function command.comment_lines() return made({ "--comment-lines" }, {}) end
	--: is_function(command.comment_lines, {  }, { OfGitStripspace })
	function command.strip_comments_() return made({ "--strip-comments" }, {}) end
	--: is_function(command.strip_comments_, {  }, { OfGitStripspace })
	function command.comment_lines_() return made({ "--comment-lines" }, {}) end
	--: is_function(command.comment_lines_, {  }, { OfGitStripspace })
	M.stripspace = command
end

--: OfGitSubmodule = { is = "git submodule", words = List(String), places = List(Place) }
--: extends(OfGitSubmodule, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git submodule", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubmodule })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "submodule" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubmodule) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubmodule })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubmodule })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubmodule })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitSubmodule })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitSubmodule })
	function command.quiet_() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet_, {  }, { OfGitSubmodule })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitSubmodule })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitSubmodule })
	function command.branch(value) return made({ "--branch=" .. words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfGitSubmodule })
	function command.force_() return made({ "--force" }, {}) end
	--: is_function(command.force_, {  }, { OfGitSubmodule })
	function command.cached() return made({ "--cached" }, {}) end
	--: is_function(command.cached, {  }, { OfGitSubmodule })
	function command.files() return made({ "--files" }, {}) end
	--: is_function(command.files, {  }, { OfGitSubmodule })
	function command.summary_limit(value) return made({ "--summary-limit=" .. words.number(value) }, {  }) end
	--: is_function(command.summary_limit, { Number }, { OfGitSubmodule })
	function command.remote() return made({ "--remote" }, {}) end
	--: is_function(command.remote, {  }, { OfGitSubmodule })
	function command.no_fetch() return made({ "--no-fetch" }, {}) end
	--: is_function(command.no_fetch, {  }, { OfGitSubmodule })
	function command.checkout() return made({ "--checkout" }, {}) end
	--: is_function(command.checkout, {  }, { OfGitSubmodule })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfGitSubmodule })
	function command.rebase() return made({ "--rebase" }, {}) end
	--: is_function(command.rebase, {  }, { OfGitSubmodule })
	function command.init() return made({ "--init" }, {}) end
	--: is_function(command.init, {  }, { OfGitSubmodule })
	function command.name(value) return made({ "--name=" .. words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfGitSubmodule })
	function command.reference(value) return made({ "--reference=" .. words.text(value) }, {  }) end
	--: is_function(command.reference, { String }, { OfGitSubmodule })
	function command.dissociate() return made({ "--dissociate" }, {}) end
	--: is_function(command.dissociate, {  }, { OfGitSubmodule })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfGitSubmodule })
	function command.depth(value) return made({ "--depth=" .. words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGitSubmodule })
	function command.recommend_shallow() return made({ "--recommend-shallow" }, {}) end
	--: is_function(command.recommend_shallow, {  }, { OfGitSubmodule })
	function command.no_recommend_shallow() return made({ "--no-recommend-shallow" }, {}) end
	--: is_function(command.no_recommend_shallow, {  }, { OfGitSubmodule })
	function command.jobs(value) return made({ "--jobs=" .. words.number(value) }, {  }) end
	--: is_function(command.jobs, { Number }, { OfGitSubmodule })
	function command.single_branch() return made({ "--single-branch" }, {}) end
	--: is_function(command.single_branch, {  }, { OfGitSubmodule })
	function command.no_single_branch() return made({ "--no-single-branch" }, {}) end
	--: is_function(command.no_single_branch, {  }, { OfGitSubmodule })
	M.submodule = command
end

--: OfGitSubmoduleAdd = { is = "git submodule add", words = List(String), places = List(Place) }
--: extends(OfGitSubmoduleAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git submodule add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubmoduleAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "submodule", "add" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubmoduleAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubmoduleAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubmoduleAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubmoduleAdd })
	function command.b(value) return made({ "-b", words.text(value) }, {  }) end
	--: is_function(command.b, { String }, { OfGitSubmoduleAdd })
	function command.f() return made({ "-f" }, {}) end
	--: is_function(command.f, {  }, { OfGitSubmoduleAdd })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitSubmoduleAdd })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfGitSubmoduleAdd })
	function command.reference(value) return made({ "--reference", words.text(value) }, {  }) end
	--: is_function(command.reference, { String }, { OfGitSubmoduleAdd })
	function command.ref_format(value) return made({ "--ref-format", words.text(value) }, {  }) end
	--: is_function(command.ref_format, { String }, { OfGitSubmoduleAdd })
	function command.depth(value) return made({ "--depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGitSubmoduleAdd })
	M.submodule_add = command
end

--: OfGitSubmoduleDeinit = { is = "git submodule deinit", words = List(String), places = List(Place) }
--: extends(OfGitSubmoduleDeinit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git submodule deinit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubmoduleDeinit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "submodule", "deinit" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubmoduleDeinit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubmoduleDeinit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubmoduleDeinit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubmoduleDeinit })
	function command.f() return made({ "-f" }, {}) end
	--: is_function(command.f, {  }, { OfGitSubmoduleDeinit })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitSubmoduleDeinit })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfGitSubmoduleDeinit })
	M.submodule_deinit = command
end

--: OfGitSubmoduleForeach = { is = "git submodule foreach", words = List(String), places = List(Place) }
--: extends(OfGitSubmoduleForeach, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git submodule foreach", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubmoduleForeach })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "submodule", "foreach" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubmoduleForeach) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubmoduleForeach })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubmoduleForeach })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubmoduleForeach })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfGitSubmoduleForeach })
	M.submodule_foreach = command
end

--: OfGitSubmoduleInit = { is = "git submodule init", words = List(String), places = List(Place) }
--: extends(OfGitSubmoduleInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git submodule init", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubmoduleInit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "submodule", "init" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubmoduleInit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubmoduleInit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubmoduleInit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubmoduleInit })
	M.submodule_init = command
end

--: OfGitSubmoduleSetBranch = { is = "git submodule set-branch", words = List(String), places = List(Place) }
--: extends(OfGitSubmoduleSetBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git submodule set-branch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubmoduleSetBranch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "submodule", "set-branch" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubmoduleSetBranch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubmoduleSetBranch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubmoduleSetBranch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubmoduleSetBranch })
	function command.b() return made({ "-b" }, {}) end
	--: is_function(command.b, {  }, { OfGitSubmoduleSetBranch })
	function command.branch() return made({ "--branch" }, {}) end
	--: is_function(command.branch, {  }, { OfGitSubmoduleSetBranch })
	function command.d() return made({ "-d" }, {}) end
	--: is_function(command.d, {  }, { OfGitSubmoduleSetBranch })
	function command.default() return made({ "--default" }, {}) end
	--: is_function(command.default, {  }, { OfGitSubmoduleSetBranch })
	M.submodule_set_branch = command
end

--: OfGitSubmoduleSetUrl = { is = "git submodule set-url", words = List(String), places = List(Place) }
--: extends(OfGitSubmoduleSetUrl, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git submodule set-url", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubmoduleSetUrl })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "submodule", "set-url" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubmoduleSetUrl) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubmoduleSetUrl })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubmoduleSetUrl })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubmoduleSetUrl })
	M.submodule_set_url = command
end

--: OfGitSubmoduleStatus = { is = "git submodule status", words = List(String), places = List(Place) }
--: extends(OfGitSubmoduleStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git submodule status", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubmoduleStatus })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "submodule", "status" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubmoduleStatus) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubmoduleStatus })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubmoduleStatus })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubmoduleStatus })
	function command.cached() return made({ "--cached" }, {}) end
	--: is_function(command.cached, {  }, { OfGitSubmoduleStatus })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfGitSubmoduleStatus })
	M.submodule_status = command
end

--: OfGitSubmoduleSummary = { is = "git submodule summary", words = List(String), places = List(Place) }
--: extends(OfGitSubmoduleSummary, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git submodule summary", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubmoduleSummary })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "submodule", "summary" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubmoduleSummary) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubmoduleSummary })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubmoduleSummary })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubmoduleSummary })
	function command.cached() return made({ "--cached" }, {}) end
	--: is_function(command.cached, {  }, { OfGitSubmoduleSummary })
	function command.files() return made({ "--files" }, {}) end
	--: is_function(command.files, {  }, { OfGitSubmoduleSummary })
	function command.n() return made({ "-n" }, {}) end
	--: is_function(command.n, {  }, { OfGitSubmoduleSummary })
	function command.summary_limit() return made({ "--summary-limit" }, {}) end
	--: is_function(command.summary_limit, {  }, { OfGitSubmoduleSummary })
	M.submodule_summary = command
end

--: OfGitSubmoduleSync = { is = "git submodule sync", words = List(String), places = List(Place) }
--: extends(OfGitSubmoduleSync, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git submodule sync", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubmoduleSync })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "submodule", "sync" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubmoduleSync) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubmoduleSync })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubmoduleSync })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubmoduleSync })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfGitSubmoduleSync })
	M.submodule_sync = command
end

--: OfGitSubmoduleUpdate = { is = "git submodule update", words = List(String), places = List(Place) }
--: extends(OfGitSubmoduleUpdate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git submodule update", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubmoduleUpdate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "submodule", "update" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubmoduleUpdate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubmoduleUpdate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubmoduleUpdate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubmoduleUpdate })
	function command.init() return made({ "--init" }, {}) end
	--: is_function(command.init, {  }, { OfGitSubmoduleUpdate })
	function command.remote() return made({ "--remote" }, {}) end
	--: is_function(command.remote, {  }, { OfGitSubmoduleUpdate })
	function command.N() return made({ "-N" }, {}) end
	--: is_function(command.N, {  }, { OfGitSubmoduleUpdate })
	function command.no_fetch() return made({ "--no-fetch" }, {}) end
	--: is_function(command.no_fetch, {  }, { OfGitSubmoduleUpdate })
	function command.f() return made({ "-f" }, {}) end
	--: is_function(command.f, {  }, { OfGitSubmoduleUpdate })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitSubmoduleUpdate })
	function command.checkout() return made({ "--checkout" }, {}) end
	--: is_function(command.checkout, {  }, { OfGitSubmoduleUpdate })
	function command.rebase() return made({ "--rebase" }, {}) end
	--: is_function(command.rebase, {  }, { OfGitSubmoduleUpdate })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfGitSubmoduleUpdate })
	function command.reference(value) return made({ "--reference=" .. words.text(value) }, {  }) end
	--: is_function(command.reference, { String }, { OfGitSubmoduleUpdate })
	function command.ref_format(value) return made({ "--ref-format=" .. words.text(value) }, {  }) end
	--: is_function(command.ref_format, { String }, { OfGitSubmoduleUpdate })
	function command.depth(value) return made({ "--depth=" .. words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGitSubmoduleUpdate })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfGitSubmoduleUpdate })
	function command.jobs(value) return made({ "--jobs", words.number(value) }, {  }) end
	--: is_function(command.jobs, { Number }, { OfGitSubmoduleUpdate })
	function command.filter(value) return made({ "--filter=" .. words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfGitSubmoduleUpdate })
	M.submodule_update = command
end

--: OfGitSubtree = { is = "git subtree", words = List(String), places = List(Place) }
--: extends(OfGitSubtree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git subtree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubtree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "subtree" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubtree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubtree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubtree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubtree })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitSubtree })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfGitSubtree })
	function command.prefix(value) return made({ "--prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.prefix, { String }, { OfGitSubtree })
	function command.gpg_sign(value) if value then return made({ "--gpg-sign=" .. words.text(value) }, {  }) end return made({ "--gpg-sign" }, {}) end
	--: is_function(command.gpg_sign, { Optional(String) }, { OfGitSubtree })
	function command.no_gpg_sign() return made({ "--no-gpg-sign" }, {}) end
	--: is_function(command.no_gpg_sign, {  }, { OfGitSubtree })
	function command.squash() return made({ "--squash" }, {}) end
	--: is_function(command.squash, {  }, { OfGitSubtree })
	function command.message(value) return made({ "--message=" .. words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfGitSubtree })
	function command.annotate(value) return made({ "--annotate=" .. words.text(value) }, {  }) end
	--: is_function(command.annotate, { String }, { OfGitSubtree })
	function command.branch(value) return made({ "--branch=" .. words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfGitSubtree })
	function command.ignore_joins() return made({ "--ignore-joins" }, {}) end
	--: is_function(command.ignore_joins, {  }, { OfGitSubtree })
	function command.onto(value) return made({ "--onto=" .. words.text(value) }, {  }) end
	--: is_function(command.onto, { String }, { OfGitSubtree })
	function command.rejoin() return made({ "--rejoin" }, {}) end
	--: is_function(command.rejoin, {  }, { OfGitSubtree })
	M.subtree = command
end

--: OfGitSubtreeAdd = { is = "git subtree add", words = List(String), places = List(Place) }
--: extends(OfGitSubtreeAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git subtree add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubtreeAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "subtree", "add" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubtreeAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubtreeAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubtreeAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubtreeAdd })
	M.subtree_add = command
end

--: OfGitSubtreeMerge = { is = "git subtree merge", words = List(String), places = List(Place) }
--: extends(OfGitSubtreeMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git subtree merge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubtreeMerge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "subtree", "merge" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubtreeMerge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubtreeMerge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubtreeMerge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubtreeMerge })
	M.subtree_merge = command
end

--: OfGitSubtreePull = { is = "git subtree pull", words = List(String), places = List(Place) }
--: extends(OfGitSubtreePull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git subtree pull", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubtreePull })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "subtree", "pull" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubtreePull) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubtreePull })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubtreePull })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubtreePull })
	M.subtree_pull = command
end

--: OfGitSubtreePush = { is = "git subtree push", words = List(String), places = List(Place) }
--: extends(OfGitSubtreePush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git subtree push", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubtreePush })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "subtree", "push" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubtreePush) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubtreePush })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubtreePush })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubtreePush })
	M.subtree_push = command
end

--: OfGitSubtreeSplit = { is = "git subtree split", words = List(String), places = List(Place) }
--: extends(OfGitSubtreeSplit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git subtree split", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSubtreeSplit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "subtree", "split" }, list)
	 end
	--: is_function(command.call, { List(OfGitSubtreeSplit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSubtreeSplit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSubtreeSplit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSubtreeSplit })
	M.subtree_split = command
end

--: OfGitSvn = { is = "git svn", words = List(String), places = List(Place) }
--: extends(OfGitSvn, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvn })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvn) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvn })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvn })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvn })
	function command.shared(value) if value then return made({ "--shared=" .. value }, {  }) end return made({ "--shared" }, {}) end
	--: is_function(command.shared, { Optional(OneOf("false", "true", "umask", "group", "all", "world", "everybody")) }, { OfGitSvn })
	function command.template(value) return made({ "--template=" .. value.path }, { value }) end
	--: is_function(command.template, { Place }, { OfGitSvn })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfGitSvn })
	function command.rmdir() return made({ "--rmdir" }, {}) end
	--: is_function(command.rmdir, {  }, { OfGitSvn })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfGitSvn })
	function command.find_copies_harder() return made({ "--find-copies-harder" }, {}) end
	--: is_function(command.find_copies_harder, {  }, { OfGitSvn })
	function command.authors_file(value) return made({ "--authors-file=" .. value.path }, { value }) end
	--: is_function(command.authors_file, { Place }, { OfGitSvn })
	function command.authors_prog(value) return made({ "--authors-prog=" .. value.path }, { value }) end
	--: is_function(command.authors_prog, { Place }, { OfGitSvn })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitSvn })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfGitSvn })
	function command.strategy(value) return made({ "--strategy=" .. words.text(value) }, {  }) end
	--: is_function(command.strategy, { String }, { OfGitSvn })
	function command.rebase_merges() return made({ "--rebase-merges" }, {}) end
	--: is_function(command.rebase_merges, {  }, { OfGitSvn })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitSvn })
	function command.use_log_author() return made({ "--use-log-author" }, {}) end
	--: is_function(command.use_log_author, {  }, { OfGitSvn })
	function command.add_author_from() return made({ "--add-author-from" }, {}) end
	--: is_function(command.add_author_from, {  }, { OfGitSvn })
	function command.id(value) return made({ "--id", words.text(value) }, {  }) end
	--: is_function(command.id, { String }, { OfGitSvn })
	function command.svn_remote(value) return made({ "--svn-remote", words.text(value) }, {  }) end
	--: is_function(command.svn_remote, { String }, { OfGitSvn })
	function command.follow_parent() return made({ "--follow-parent" }, {}) end
	--: is_function(command.follow_parent, {  }, { OfGitSvn })
	M.svn = command
end

--: OfGitSvnBlame = { is = "git svn blame", words = List(String), places = List(Place) }
--: extends(OfGitSvnBlame, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn blame", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnBlame })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "blame" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnBlame) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnBlame })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnBlame })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnBlame })
	function command.git_format() return made({ "--git-format" }, {}) end
	--: is_function(command.git_format, {  }, { OfGitSvnBlame })
	M.svn_blame = command
end

--: OfGitSvnBranch = { is = "git svn branch", words = List(String), places = List(Place) }
--: extends(OfGitSvnBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn branch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnBranch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "branch" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnBranch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnBranch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnBranch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnBranch })
	function command.message() return made({ "--message" }, {}) end
	--: is_function(command.message, {  }, { OfGitSvnBranch })
	function command.tag() return made({ "--tag" }, {}) end
	--: is_function(command.tag, {  }, { OfGitSvnBranch })
	function command.destination(value) return made({ "--destination=" .. value.path }, { value }) end
	--: is_function(command.destination, { Place }, { OfGitSvnBranch })
	function command.username() return made({ "--username" }, {}) end
	--: is_function(command.username, {  }, { OfGitSvnBranch })
	function command.commit_url() return made({ "--commit-url" }, {}) end
	--: is_function(command.commit_url, {  }, { OfGitSvnBranch })
	function command.parents() return made({ "--parents" }, {}) end
	--: is_function(command.parents, {  }, { OfGitSvnBranch })
	M.svn_branch = command
end

--: OfGitSvnClone = { is = "git svn clone", words = List(String), places = List(Place) }
--: extends(OfGitSvnClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn clone", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnClone })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "clone" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnClone) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnClone })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnClone })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnClone })
	function command.preserve_empty_dirs() return made({ "--preserve-empty-dirs" }, {}) end
	--: is_function(command.preserve_empty_dirs, {  }, { OfGitSvnClone })
	function command.placeholder_filename(value) return made({ "--placeholder-filename=" .. value.path }, { value }) end
	--: is_function(command.placeholder_filename, { Place }, { OfGitSvnClone })
	M.svn_clone = command
end

--: OfGitSvnCommitDiff = { is = "git svn commit-diff", words = List(String), places = List(Place) }
--: extends(OfGitSvnCommitDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn commit-diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnCommitDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "commit-diff" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnCommitDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnCommitDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnCommitDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnCommitDiff })
	function command.message(value) return made({ "--message=" .. words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfGitSvnCommitDiff })
	function command.file(value) return made({ "--file=" .. value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfGitSvnCommitDiff })
	M.svn_commit_diff = command
end

--: OfGitSvnCreateIgnore = { is = "git svn create-ignore", words = List(String), places = List(Place) }
--: extends(OfGitSvnCreateIgnore, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn create-ignore", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnCreateIgnore })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "create-ignore" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnCreateIgnore) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnCreateIgnore })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnCreateIgnore })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnCreateIgnore })
	M.svn_create_ignore = command
end

--: OfGitSvnDcommit = { is = "git svn dcommit", words = List(String), places = List(Place) }
--: extends(OfGitSvnDcommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn dcommit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnDcommit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "dcommit" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnDcommit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnDcommit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnDcommit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnDcommit })
	function command.no_rebase() return made({ "--no-rebase" }, {}) end
	--: is_function(command.no_rebase, {  }, { OfGitSvnDcommit })
	function command.commit_url(value) return made({ "--commit-url", words.text(value) }, {  }) end
	--: is_function(command.commit_url, { String }, { OfGitSvnDcommit })
	function command.mergeinfo(value) return made({ "--mergeinfo=" .. words.text(value) }, {  }) end
	--: is_function(command.mergeinfo, { String }, { OfGitSvnDcommit })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfGitSvnDcommit })
	M.svn_dcommit = command
end

--: OfGitSvnFetch = { is = "git svn fetch", words = List(String), places = List(Place) }
--: extends(OfGitSvnFetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn fetch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnFetch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "fetch" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnFetch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnFetch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnFetch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnFetch })
	function command.localtime() return made({ "--localtime" }, {}) end
	--: is_function(command.localtime, {  }, { OfGitSvnFetch })
	function command.parent() return made({ "--parent" }, {}) end
	--: is_function(command.parent, {  }, { OfGitSvnFetch })
	function command.ignore_refs(value) return made({ "--ignore-refs=" .. words.text(value) }, {  }) end
	--: is_function(command.ignore_refs, { String }, { OfGitSvnFetch })
	function command.ignore_paths(value) return made({ "--ignore-paths=" .. words.text(value) }, {  }) end
	--: is_function(command.ignore_paths, { String }, { OfGitSvnFetch })
	function command.include_paths(value) return made({ "--include-paths=" .. words.text(value) }, {  }) end
	--: is_function(command.include_paths, { String }, { OfGitSvnFetch })
	function command.log_window_size(value) return made({ "--log-window-size=" .. words.number(value) }, {  }) end
	--: is_function(command.log_window_size, { Number }, { OfGitSvnFetch })
	M.svn_fetch = command
end

--: OfGitSvnFindRev = { is = "git svn find-rev", words = List(String), places = List(Place) }
--: extends(OfGitSvnFindRev, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn find-rev", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnFindRev })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "find-rev" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnFindRev) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnFindRev })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnFindRev })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnFindRev })
	function command.before() return made({ "--before" }, {}) end
	--: is_function(command.before, {  }, { OfGitSvnFindRev })
	function command.after() return made({ "--after" }, {}) end
	--: is_function(command.after, {  }, { OfGitSvnFindRev })
	M.svn_find_rev = command
end

--: OfGitSvnGc = { is = "git svn gc", words = List(String), places = List(Place) }
--: extends(OfGitSvnGc, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn gc", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnGc })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "gc" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnGc) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnGc })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnGc })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnGc })
	M.svn_gc = command
end

--: OfGitSvnInfo = { is = "git svn info", words = List(String), places = List(Place) }
--: extends(OfGitSvnInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn info", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnInfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "info" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnInfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnInfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnInfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnInfo })
	M.svn_info = command
end

--: OfGitSvnInit = { is = "git svn init", words = List(String), places = List(Place) }
--: extends(OfGitSvnInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn init", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnInit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "init" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnInit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnInit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnInit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnInit })
	function command.trunk(value) return made({ "--trunk=" .. words.text(value) }, {  }) end
	--: is_function(command.trunk, { String }, { OfGitSvnInit })
	function command.tags(value) return made({ "--tags=" .. words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfGitSvnInit })
	function command.branches(value) return made({ "--branches=" .. words.text(value) }, {  }) end
	--: is_function(command.branches, { String }, { OfGitSvnInit })
	function command.stdlayout() return made({ "--stdlayout" }, {}) end
	--: is_function(command.stdlayout, {  }, { OfGitSvnInit })
	function command.no_metadata() return made({ "--no-metadata" }, {}) end
	--: is_function(command.no_metadata, {  }, { OfGitSvnInit })
	function command.use_svm_props() return made({ "--use-svm-props" }, {}) end
	--: is_function(command.use_svm_props, {  }, { OfGitSvnInit })
	function command.use_svnsync_props() return made({ "--use-svnsync-props" }, {}) end
	--: is_function(command.use_svnsync_props, {  }, { OfGitSvnInit })
	function command.rewrite_root(value) return made({ "--rewrite-root=" .. words.text(value) }, {  }) end
	--: is_function(command.rewrite_root, { String }, { OfGitSvnInit })
	function command.rewrite_uuid(value) return made({ "--rewrite-uuid=" .. words.text(value) }, {  }) end
	--: is_function(command.rewrite_uuid, { String }, { OfGitSvnInit })
	function command.username(value) return made({ "--username=" .. words.text(value) }, {  }) end
	--: is_function(command.username, { String }, { OfGitSvnInit })
	function command.prefix(value) return made({ "--prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.prefix, { String }, { OfGitSvnInit })
	function command.ignore_refs(value) return made({ "--ignore-refs=" .. words.text(value) }, {  }) end
	--: is_function(command.ignore_refs, { String }, { OfGitSvnInit })
	function command.ignore_paths(value) return made({ "--ignore-paths=" .. words.text(value) }, {  }) end
	--: is_function(command.ignore_paths, { String }, { OfGitSvnInit })
	function command.include_paths(value) return made({ "--include-paths=" .. words.text(value) }, {  }) end
	--: is_function(command.include_paths, { String }, { OfGitSvnInit })
	function command.no_minimize_url() return made({ "--no-minimize-url" }, {}) end
	--: is_function(command.no_minimize_url, {  }, { OfGitSvnInit })
	M.svn_init = command
end

--: OfGitSvnLog = { is = "git svn log", words = List(String), places = List(Place) }
--: extends(OfGitSvnLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn log", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnLog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "log" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnLog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnLog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnLog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnLog })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfGitSvnLog })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitSvnLog })
	function command.limit(value) return made({ "--limit=" .. words.number(value) }, {  }) end
	--: is_function(command.limit, { Number }, { OfGitSvnLog })
	function command.incremental() return made({ "--incremental" }, {}) end
	--: is_function(command.incremental, {  }, { OfGitSvnLog })
	function command.show_commit() return made({ "--show-commit" }, {}) end
	--: is_function(command.show_commit, {  }, { OfGitSvnLog })
	function command.oneline() return made({ "--oneline" }, {}) end
	--: is_function(command.oneline, {  }, { OfGitSvnLog })
	M.svn_log = command
end

--: OfGitSvnMkdirs = { is = "git svn mkdirs", words = List(String), places = List(Place) }
--: extends(OfGitSvnMkdirs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn mkdirs", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnMkdirs })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "mkdirs" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnMkdirs) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnMkdirs })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnMkdirs })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnMkdirs })
	M.svn_mkdirs = command
end

--: OfGitSvnPropget = { is = "git svn propget", words = List(String), places = List(Place) }
--: extends(OfGitSvnPropget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn propget", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnPropget })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "propget" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnPropget) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnPropget })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnPropget })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnPropget })
	M.svn_propget = command
end

--: OfGitSvnProplist = { is = "git svn proplist", words = List(String), places = List(Place) }
--: extends(OfGitSvnProplist, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn proplist", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnProplist })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "proplist" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnProplist) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnProplist })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnProplist })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnProplist })
	M.svn_proplist = command
end

--: OfGitSvnPropset = { is = "git svn propset", words = List(String), places = List(Place) }
--: extends(OfGitSvnPropset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn propset", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnPropset })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "propset" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnPropset) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnPropset })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnPropset })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnPropset })
	M.svn_propset = command
end

--: OfGitSvnRebase = { is = "git svn rebase", words = List(String), places = List(Place) }
--: extends(OfGitSvnRebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn rebase", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnRebase })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "rebase" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnRebase) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnRebase })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnRebase })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnRebase })
	function command.local_() return made({ "--local" }, {}) end
	--: is_function(command.local_, {  }, { OfGitSvnRebase })
	M.svn_rebase = command
end

--: OfGitSvnReset = { is = "git svn reset", words = List(String), places = List(Place) }
--: extends(OfGitSvnReset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn reset", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnReset })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "reset" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnReset) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnReset })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnReset })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnReset })
	function command.revision(value) return made({ "--revision=" .. words.number(value) }, {  }) end
	--: is_function(command.revision, { Number }, { OfGitSvnReset })
	function command.parent() return made({ "--parent" }, {}) end
	--: is_function(command.parent, {  }, { OfGitSvnReset })
	M.svn_reset = command
end

--: OfGitSvnSetTree = { is = "git svn set-tree", words = List(String), places = List(Place) }
--: extends(OfGitSvnSetTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn set-tree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnSetTree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "set-tree" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnSetTree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnSetTree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnSetTree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnSetTree })
	M.svn_set_tree = command
end

--: OfGitSvnShowExternals = { is = "git svn show-externals", words = List(String), places = List(Place) }
--: extends(OfGitSvnShowExternals, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn show-externals", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnShowExternals })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "show-externals" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnShowExternals) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnShowExternals })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnShowExternals })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnShowExternals })
	M.svn_show_externals = command
end

--: OfGitSvnShowIgnore = { is = "git svn show-ignore", words = List(String), places = List(Place) }
--: extends(OfGitSvnShowIgnore, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn show-ignore", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnShowIgnore })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "show-ignore" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnShowIgnore) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnShowIgnore })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnShowIgnore })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnShowIgnore })
	M.svn_show_ignore = command
end

--: OfGitSvnSvn = { is = "git svn svn", words = List(String), places = List(Place) }
--: extends(OfGitSvnSvn, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn svn", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnSvn })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "svn" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnSvn) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnSvn })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnSvn })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnSvn })
	M.svn_svn = command
end

--: OfGitSvnTag = { is = "git svn tag", words = List(String), places = List(Place) }
--: extends(OfGitSvnTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git svn tag", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSvnTag })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "svn", "tag" }, list)
	 end
	--: is_function(command.call, { List(OfGitSvnTag) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSvnTag })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSvnTag })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSvnTag })
	M.svn_tag = command
end

--: OfGitSwitch = { is = "git switch", words = List(String), places = List(Place) }
--: extends(OfGitSwitch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git switch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSwitch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "switch" }, list)
	 end
	--: is_function(command.call, { List(OfGitSwitch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSwitch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSwitch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSwitch })
	function command.no_guess() return made({ "--no-guess" }, {}) end
	--: is_function(command.no_guess, {  }, { OfGitSwitch })
	function command.detach() return made({ "--detach" }, {}) end
	--: is_function(command.detach, {  }, { OfGitSwitch })
	function command.create(value) return made({ "--create", words.text(value) }, {  }) end
	--: is_function(command.create, { String }, { OfGitSwitch })
	function command.force_create(value) return made({ "--force-create", words.text(value) }, {  }) end
	--: is_function(command.force_create, { String }, { OfGitSwitch })
	function command.detach_() return made({ "--detach" }, {}) end
	--: is_function(command.detach_, {  }, { OfGitSwitch })
	function command.guess() return made({ "--guess" }, {}) end
	--: is_function(command.guess, {  }, { OfGitSwitch })
	function command.no_guess_() return made({ "--no-guess" }, {}) end
	--: is_function(command.no_guess_, {  }, { OfGitSwitch })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitSwitch })
	function command.discard_changes() return made({ "--discard-changes" }, {}) end
	--: is_function(command.discard_changes, {  }, { OfGitSwitch })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfGitSwitch })
	function command.conflict(value) return made({ "--conflict=" .. words.text(value) }, {  }) end
	--: is_function(command.conflict, { String }, { OfGitSwitch })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitSwitch })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfGitSwitch })
	function command.no_progress() return made({ "--no-progress" }, {}) end
	--: is_function(command.no_progress, {  }, { OfGitSwitch })
	function command.track(value) if value then return made({ "--track", value }, {  }) end return made({ "--track" }, {}) end
	--: is_function(command.track, { Optional(OneOf("direct", "inherit")) }, { OfGitSwitch })
	function command.no_track() return made({ "--no-track" }, {}) end
	--: is_function(command.no_track, {  }, { OfGitSwitch })
	function command.orphan(value) return made({ "--orphan", words.text(value) }, {  }) end
	--: is_function(command.orphan, { String }, { OfGitSwitch })
	function command.ignore_other_worktrees() return made({ "--ignore-other-worktrees" }, {}) end
	--: is_function(command.ignore_other_worktrees, {  }, { OfGitSwitch })
	function command.recurse_submodules() return made({ "--recurse-submodules" }, {}) end
	--: is_function(command.recurse_submodules, {  }, { OfGitSwitch })
	function command.no_recurse_submodules() return made({ "--no-recurse-submodules" }, {}) end
	--: is_function(command.no_recurse_submodules, {  }, { OfGitSwitch })
	M.switch = command
end

--: OfGitSymbolicRef = { is = "git symbolic-ref", words = List(String), places = List(Place) }
--: extends(OfGitSymbolicRef, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git symbolic-ref", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitSymbolicRef })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "symbolic-ref" }, list)
	 end
	--: is_function(command.call, { List(OfGitSymbolicRef) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitSymbolicRef })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitSymbolicRef })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitSymbolicRef })
	function command.no_recurse() return made({ "--no-recurse" }, {}) end
	--: is_function(command.no_recurse, {  }, { OfGitSymbolicRef })
	function command.delete() return made({ "--delete" }, {}) end
	--: is_function(command.delete, {  }, { OfGitSymbolicRef })
	function command.delete_() return made({ "--delete" }, {}) end
	--: is_function(command.delete_, {  }, { OfGitSymbolicRef })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitSymbolicRef })
	function command.short() return made({ "--short" }, {}) end
	--: is_function(command.short, {  }, { OfGitSymbolicRef })
	function command.recurse() return made({ "--recurse" }, {}) end
	--: is_function(command.recurse, {  }, { OfGitSymbolicRef })
	function command.no_recurse_() return made({ "--no-recurse" }, {}) end
	--: is_function(command.no_recurse_, {  }, { OfGitSymbolicRef })
	function command.m(value) return made({ "-m", words.text(value) }, {  }) end
	--: is_function(command.m, { String }, { OfGitSymbolicRef })
	M.symbolic_ref = command
end

--: OfGitTag = { is = "git tag", words = List(String), places = List(Place) }
--: extends(OfGitTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git tag", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitTag })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "tag" }, list)
	 end
	--: is_function(command.call, { List(OfGitTag) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitTag })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitTag })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitTag })
	function command.annotate() return made({ "--annotate" }, {}) end
	--: is_function(command.annotate, {  }, { OfGitTag })
	function command.sign() return made({ "--sign" }, {}) end
	--: is_function(command.sign, {  }, { OfGitTag })
	function command.no_sign() return made({ "--no-sign" }, {}) end
	--: is_function(command.no_sign, {  }, { OfGitTag })
	function command.local_user(value) return made({ "--local-user=" .. words.text(value) }, {  }) end
	--: is_function(command.local_user, { String }, { OfGitTag })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitTag })
	function command.delete() return made({ "--delete" }, {}) end
	--: is_function(command.delete, {  }, { OfGitTag })
	function command.verify() return made({ "--verify" }, {}) end
	--: is_function(command.verify, {  }, { OfGitTag })
	function command.n(value) return made({ "-n" .. words.number(value) }, {  }) end
	--: is_function(command.n, { Number }, { OfGitTag })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfGitTag })
	function command.sort(value) return made({ "--sort=" .. words.text(value) }, {  }) end
	--: is_function(command.sort, { String }, { OfGitTag })
	function command.color(value) if value then return made({ "--color=" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfGitTag })
	function command.ignore_case() return made({ "--ignore-case" }, {}) end
	--: is_function(command.ignore_case, {  }, { OfGitTag })
	function command.omit_empty() return made({ "--omit-empty" }, {}) end
	--: is_function(command.omit_empty, {  }, { OfGitTag })
	function command.column(value) if value then return made({ "--column=" .. words.text(value) }, {  }) end return made({ "--column" }, {}) end
	--: is_function(command.column, { Optional(String) }, { OfGitTag })
	function command.no_column() return made({ "--no-column" }, {}) end
	--: is_function(command.no_column, {  }, { OfGitTag })
	function command.contains(value) if value then return made({ "--contains", words.text(value) }, {  }) end return made({ "--contains" }, {}) end
	--: is_function(command.contains, { Optional(String) }, { OfGitTag })
	function command.no_contains(value) if value then return made({ "--no-contains", words.text(value) }, {  }) end return made({ "--no-contains" }, {}) end
	--: is_function(command.no_contains, { Optional(String) }, { OfGitTag })
	function command.merged(value) if value then return made({ "--merged", words.text(value) }, {  }) end return made({ "--merged" }, {}) end
	--: is_function(command.merged, { Optional(String) }, { OfGitTag })
	function command.no_merged(value) if value then return made({ "--no-merged", words.text(value) }, {  }) end return made({ "--no-merged" }, {}) end
	--: is_function(command.no_merged, { Optional(String) }, { OfGitTag })
	function command.points_at(value) if value then return made({ "--points-at", words.text(value) }, {  }) end return made({ "--points-at" }, {}) end
	--: is_function(command.points_at, { Optional(String) }, { OfGitTag })
	function command.message(value) return made({ "--message=" .. words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfGitTag })
	function command.file(value) return made({ "--file=" .. value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfGitTag })
	function command.trailer(value) return made({ "--trailer", words.text(value) }, {  }) end
	--: is_function(command.trailer, { String }, { OfGitTag })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfGitTag })
	function command.cleanup(value) return made({ "--cleanup=" .. words.text(value) }, {  }) end
	--: is_function(command.cleanup, { String }, { OfGitTag })
	function command.create_reflog() return made({ "--create-reflog" }, {}) end
	--: is_function(command.create_reflog, {  }, { OfGitTag })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfGitTag })
	M.tag = command
end

--: OfGitUnpackFile = { is = "git unpack-file", words = List(String), places = List(Place) }
--: extends(OfGitUnpackFile, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git unpack-file", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitUnpackFile })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "unpack-file" }, list)
	 end
	--: is_function(command.call, { List(OfGitUnpackFile) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitUnpackFile })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitUnpackFile })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitUnpackFile })
	M.unpack_file = command
end

--: OfGitUnpackObjects = { is = "git unpack-objects", words = List(String), places = List(Place) }
--: extends(OfGitUnpackObjects, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git unpack-objects", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitUnpackObjects })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "unpack-objects" }, list)
	 end
	--: is_function(command.call, { List(OfGitUnpackObjects) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitUnpackObjects })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitUnpackObjects })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitUnpackObjects })
	function command.n() return made({ "-n" }, {}) end
	--: is_function(command.n, {  }, { OfGitUnpackObjects })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGitUnpackObjects })
	function command.r() return made({ "-r" }, {}) end
	--: is_function(command.r, {  }, { OfGitUnpackObjects })
	function command.strict() return made({ "--strict" }, {}) end
	--: is_function(command.strict, {  }, { OfGitUnpackObjects })
	function command.max_input_size(value) return made({ "--max-input-size=" .. words.text(value) }, {  }) end
	--: is_function(command.max_input_size, { String }, { OfGitUnpackObjects })
	M.unpack_objects = command
end

--: OfGitUpdateIndex = { is = "git update-index", words = List(String), places = List(Place) }
--: extends(OfGitUpdateIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git update-index", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitUpdateIndex })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "update-index" }, list)
	 end
	--: is_function(command.call, { List(OfGitUpdateIndex) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitUpdateIndex })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitUpdateIndex })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitUpdateIndex })
	function command.add() return made({ "--add" }, {}) end
	--: is_function(command.add, {  }, { OfGitUpdateIndex })
	function command.remove() return made({ "--remove" }, {}) end
	--: is_function(command.remove, {  }, { OfGitUpdateIndex })
	function command.refresh() return made({ "--refresh" }, {}) end
	--: is_function(command.refresh, {  }, { OfGitUpdateIndex })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfGitUpdateIndex })
	function command.ignore_submodules() return made({ "--ignore-submodules" }, {}) end
	--: is_function(command.ignore_submodules, {  }, { OfGitUpdateIndex })
	function command.unmerged() return made({ "--unmerged" }, {}) end
	--: is_function(command.unmerged, {  }, { OfGitUpdateIndex })
	function command.ignore_missing() return made({ "--ignore-missing" }, {}) end
	--: is_function(command.ignore_missing, {  }, { OfGitUpdateIndex })
	function command.cacheinfo(value) return made({ "--cacheinfo", words.text(value) }, {  }) end
	--: is_function(command.cacheinfo, { String }, { OfGitUpdateIndex })
	function command.cacheinfo_(value, value_2, value_3) return made({ "--cacheinfo", words.text(value), words.text(value_2), value_3.path }, { value_3 }) end
	--: is_function(command.cacheinfo_, { String, String, Place }, { OfGitUpdateIndex })
	function command.index_info() return made({ "--index-info" }, {}) end
	--: is_function(command.index_info, {  }, { OfGitUpdateIndex })
	function command.chmod(value) return made({ "--chmod=" .. words.text(value) }, {  }) end
	--: is_function(command.chmod, { String }, { OfGitUpdateIndex })
	function command.assume_unchanged() return made({ "--assume-unchanged" }, {}) end
	--: is_function(command.assume_unchanged, {  }, { OfGitUpdateIndex })
	function command.no_assume_unchanged() return made({ "--no-assume-unchanged" }, {}) end
	--: is_function(command.no_assume_unchanged, {  }, { OfGitUpdateIndex })
	function command.really_refresh() return made({ "--really-refresh" }, {}) end
	--: is_function(command.really_refresh, {  }, { OfGitUpdateIndex })
	function command.skip_worktree() return made({ "--skip-worktree" }, {}) end
	--: is_function(command.skip_worktree, {  }, { OfGitUpdateIndex })
	function command.no_skip_worktree() return made({ "--no-skip-worktree" }, {}) end
	--: is_function(command.no_skip_worktree, {  }, { OfGitUpdateIndex })
	function command.ignore_skip_worktree_entries() return made({ "--ignore-skip-worktree-entries" }, {}) end
	--: is_function(command.ignore_skip_worktree_entries, {  }, { OfGitUpdateIndex })
	function command.no_ignore_skip_worktree_entries() return made({ "--no-ignore-skip-worktree-entries" }, {}) end
	--: is_function(command.no_ignore_skip_worktree_entries, {  }, { OfGitUpdateIndex })
	function command.fsmonitor_valid() return made({ "--fsmonitor-valid" }, {}) end
	--: is_function(command.fsmonitor_valid, {  }, { OfGitUpdateIndex })
	function command.no_fsmonitor_valid() return made({ "--no-fsmonitor-valid" }, {}) end
	--: is_function(command.no_fsmonitor_valid, {  }, { OfGitUpdateIndex })
	function command.again() return made({ "--again" }, {}) end
	--: is_function(command.again, {  }, { OfGitUpdateIndex })
	function command.unresolve() return made({ "--unresolve" }, {}) end
	--: is_function(command.unresolve, {  }, { OfGitUpdateIndex })
	function command.info_only() return made({ "--info-only" }, {}) end
	--: is_function(command.info_only, {  }, { OfGitUpdateIndex })
	function command.force_remove() return made({ "--force-remove" }, {}) end
	--: is_function(command.force_remove, {  }, { OfGitUpdateIndex })
	function command.replace() return made({ "--replace" }, {}) end
	--: is_function(command.replace, {  }, { OfGitUpdateIndex })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitUpdateIndex })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitUpdateIndex })
	function command.index_version(value) return made({ "--index-version", words.number(value) }, {  }) end
	--: is_function(command.index_version, { Number }, { OfGitUpdateIndex })
	function command.show_index_version() return made({ "--show-index-version" }, {}) end
	--: is_function(command.show_index_version, {  }, { OfGitUpdateIndex })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitUpdateIndex })
	function command.split_index() return made({ "--split-index" }, {}) end
	--: is_function(command.split_index, {  }, { OfGitUpdateIndex })
	function command.no_split_index() return made({ "--no-split-index" }, {}) end
	--: is_function(command.no_split_index, {  }, { OfGitUpdateIndex })
	function command.untracked_cache() return made({ "--untracked-cache" }, {}) end
	--: is_function(command.untracked_cache, {  }, { OfGitUpdateIndex })
	function command.no_untracked_cache() return made({ "--no-untracked-cache" }, {}) end
	--: is_function(command.no_untracked_cache, {  }, { OfGitUpdateIndex })
	function command.test_untracked_cache() return made({ "--test-untracked-cache" }, {}) end
	--: is_function(command.test_untracked_cache, {  }, { OfGitUpdateIndex })
	function command.force_untracked_cache() return made({ "--force-untracked-cache" }, {}) end
	--: is_function(command.force_untracked_cache, {  }, { OfGitUpdateIndex })
	function command.fsmonitor() return made({ "--fsmonitor" }, {}) end
	--: is_function(command.fsmonitor, {  }, { OfGitUpdateIndex })
	function command.no_fsmonitor() return made({ "--no-fsmonitor" }, {}) end
	--: is_function(command.no_fsmonitor, {  }, { OfGitUpdateIndex })
	M.update_index = command
end

--: OfGitUpdateRef = { is = "git update-ref", words = List(String), places = List(Place) }
--: extends(OfGitUpdateRef, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git update-ref", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitUpdateRef })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "update-ref" }, list)
	 end
	--: is_function(command.call, { List(OfGitUpdateRef) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitUpdateRef })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitUpdateRef })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitUpdateRef })
	function command.m(value) return made({ "-m", words.text(value) }, {  }) end
	--: is_function(command.m, { String }, { OfGitUpdateRef })
	function command.no_deref() return made({ "--no-deref" }, {}) end
	--: is_function(command.no_deref, {  }, { OfGitUpdateRef })
	function command.d(value) return made({ "-d", words.text(value) }, {  }) end
	--: is_function(command.d, { String }, { OfGitUpdateRef })
	function command.create_reflog() return made({ "--create-reflog" }, {}) end
	--: is_function(command.create_reflog, {  }, { OfGitUpdateRef })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfGitUpdateRef })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitUpdateRef })
	function command.batch_updates() return made({ "--batch-updates" }, {}) end
	--: is_function(command.batch_updates, {  }, { OfGitUpdateRef })
	M.update_ref = command
end

--: OfGitUpdateServerInfo = { is = "git update-server-info", words = List(String), places = List(Place) }
--: extends(OfGitUpdateServerInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git update-server-info", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitUpdateServerInfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "update-server-info" }, list)
	 end
	--: is_function(command.call, { List(OfGitUpdateServerInfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitUpdateServerInfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitUpdateServerInfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitUpdateServerInfo })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitUpdateServerInfo })
	function command.force_() return made({ "--force" }, {}) end
	--: is_function(command.force_, {  }, { OfGitUpdateServerInfo })
	M.update_server_info = command
end

--: OfGitUploadArchive = { is = "git upload-archive", words = List(String), places = List(Place) }
--: extends(OfGitUploadArchive, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git upload-archive", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitUploadArchive })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "upload-archive" }, list)
	 end
	--: is_function(command.call, { List(OfGitUploadArchive) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitUploadArchive })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitUploadArchive })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitUploadArchive })
	M.upload_archive = command
end

--: OfGitUrlParse = { is = "git url-parse", words = List(String), places = List(Place) }
--: extends(OfGitUrlParse, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git url-parse", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitUrlParse })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "url-parse" }, list)
	 end
	--: is_function(command.call, { List(OfGitUrlParse) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitUrlParse })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitUrlParse })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitUrlParse })
	function command.component(value) return made({ "--component", words.text(value) }, {  }) end
	--: is_function(command.component, { String }, { OfGitUrlParse })
	M.url_parse = command
end

--: OfGitVar = { is = "git var", words = List(String), places = List(Place) }
--: extends(OfGitVar, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git var", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitVar })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "var" }, list)
	 end
	--: is_function(command.call, { List(OfGitVar) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitVar })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitVar })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitVar })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfGitVar })
	M.var = command
end

--: OfGitVerifyCommit = { is = "git verify-commit", words = List(String), places = List(Place) }
--: extends(OfGitVerifyCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git verify-commit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitVerifyCommit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "verify-commit" }, list)
	 end
	--: is_function(command.call, { List(OfGitVerifyCommit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitVerifyCommit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitVerifyCommit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitVerifyCommit })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitVerifyCommit })
	function command.raw_() return made({ "--raw" }, {}) end
	--: is_function(command.raw_, {  }, { OfGitVerifyCommit })
	function command.verbose_() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose_, {  }, { OfGitVerifyCommit })
	M.verify_commit = command
end

--: OfGitVerifyPack = { is = "git verify-pack", words = List(String), places = List(Place) }
--: extends(OfGitVerifyPack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git verify-pack", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitVerifyPack })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "verify-pack" }, list)
	 end
	--: is_function(command.call, { List(OfGitVerifyPack) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitVerifyPack })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitVerifyPack })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitVerifyPack })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitVerifyPack })
	function command.stat_only() return made({ "--stat-only" }, {}) end
	--: is_function(command.stat_only, {  }, { OfGitVerifyPack })
	function command.verbose_() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose_, {  }, { OfGitVerifyPack })
	function command.stat_only_() return made({ "--stat-only" }, {}) end
	--: is_function(command.stat_only_, {  }, { OfGitVerifyPack })
	M.verify_pack = command
end

--: OfGitVerifyTag = { is = "git verify-tag", words = List(String), places = List(Place) }
--: extends(OfGitVerifyTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git verify-tag", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitVerifyTag })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "verify-tag" }, list)
	 end
	--: is_function(command.call, { List(OfGitVerifyTag) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitVerifyTag })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitVerifyTag })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitVerifyTag })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitVerifyTag })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfGitVerifyTag })
	function command.raw_() return made({ "--raw" }, {}) end
	--: is_function(command.raw_, {  }, { OfGitVerifyTag })
	function command.verbose_() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose_, {  }, { OfGitVerifyTag })
	M.verify_tag = command
end

--: OfGitVersion = { is = "git version", words = List(String), places = List(Place) }
--: extends(OfGitVersion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git version", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitVersion })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "version" }, list)
	 end
	--: is_function(command.call, { List(OfGitVersion) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitVersion })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitVersion })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitVersion })
	function command.build_options() return made({ "--build-options" }, {}) end
	--: is_function(command.build_options, {  }, { OfGitVersion })
	M.version = command
end

--: OfGitWhatchanged = { is = "git whatchanged", words = List(String), places = List(Place) }
--: extends(OfGitWhatchanged, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git whatchanged", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitWhatchanged })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "whatchanged" }, list)
	 end
	--: is_function(command.call, { List(OfGitWhatchanged) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitWhatchanged })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitWhatchanged })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitWhatchanged })
	M.whatchanged = command
end

--: OfGitWorktree = { is = "git worktree", words = List(String), places = List(Place) }
--: extends(OfGitWorktree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git worktree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitWorktree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "worktree" }, list)
	 end
	--: is_function(command.call, { List(OfGitWorktree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitWorktree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitWorktree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitWorktree })
	function command.detach() return made({ "--detach" }, {}) end
	--: is_function(command.detach, {  }, { OfGitWorktree })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfGitWorktree })
	function command.b(value) return made({ "-b", words.text(value) }, {  }) end
	--: is_function(command.b, { String }, { OfGitWorktree })
	function command.B(value) return made({ "-B", words.text(value) }, {  }) end
	--: is_function(command.B, { String }, { OfGitWorktree })
	function command.detach_() return made({ "--detach" }, {}) end
	--: is_function(command.detach_, {  }, { OfGitWorktree })
	function command.checkout() return made({ "--checkout" }, {}) end
	--: is_function(command.checkout, {  }, { OfGitWorktree })
	function command.no_checkout() return made({ "--no-checkout" }, {}) end
	--: is_function(command.no_checkout, {  }, { OfGitWorktree })
	function command.guess_remote() return made({ "--guess-remote" }, {}) end
	--: is_function(command.guess_remote, {  }, { OfGitWorktree })
	function command.no_guess_remote() return made({ "--no-guess-remote" }, {}) end
	--: is_function(command.no_guess_remote, {  }, { OfGitWorktree })
	function command.relative_paths() return made({ "--relative-paths" }, {}) end
	--: is_function(command.relative_paths, {  }, { OfGitWorktree })
	function command.no_relative_paths() return made({ "--no-relative-paths" }, {}) end
	--: is_function(command.no_relative_paths, {  }, { OfGitWorktree })
	function command.track() return made({ "--track" }, {}) end
	--: is_function(command.track, {  }, { OfGitWorktree })
	function command.no_track() return made({ "--no-track" }, {}) end
	--: is_function(command.no_track, {  }, { OfGitWorktree })
	function command.lock() return made({ "--lock" }, {}) end
	--: is_function(command.lock, {  }, { OfGitWorktree })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfGitWorktree })
	function command.orphan() return made({ "--orphan" }, {}) end
	--: is_function(command.orphan, {  }, { OfGitWorktree })
	function command.porcelain() return made({ "--porcelain" }, {}) end
	--: is_function(command.porcelain, {  }, { OfGitWorktree })
	function command.z() return made({ "-z" }, {}) end
	--: is_function(command.z, {  }, { OfGitWorktree })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfGitWorktree })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGitWorktree })
	function command.expire(value) return made({ "--expire", words.text(value) }, {  }) end
	--: is_function(command.expire, { String }, { OfGitWorktree })
	function command.reason(value) return made({ "--reason", words.text(value) }, {  }) end
	--: is_function(command.reason, { String }, { OfGitWorktree })
	M.worktree = command
end

--: OfGitWorktreeAdd = { is = "git worktree add", words = List(String), places = List(Place) }
--: extends(OfGitWorktreeAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git worktree add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitWorktreeAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "worktree", "add" }, list)
	 end
	--: is_function(command.call, { List(OfGitWorktreeAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitWorktreeAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitWorktreeAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitWorktreeAdd })
	M.worktree_add = command
end

--: OfGitWorktreeRepair = { is = "git worktree repair", words = List(String), places = List(Place) }
--: extends(OfGitWorktreeRepair, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git worktree repair", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitWorktreeRepair })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "worktree", "repair" }, list)
	 end
	--: is_function(command.call, { List(OfGitWorktreeRepair) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitWorktreeRepair })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitWorktreeRepair })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitWorktreeRepair })
	M.worktree_repair = command
end

--: OfGitWriteTree = { is = "git write-tree", words = List(String), places = List(Place) }
--: extends(OfGitWriteTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "git write-tree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGitWriteTree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("git", { "write-tree" }, list)
	 end
	--: is_function(command.call, { List(OfGitWriteTree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGitWriteTree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGitWriteTree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGitWriteTree })
	function command.missing_ok() return made({ "--missing-ok" }, {}) end
	--: is_function(command.missing_ok, {  }, { OfGitWriteTree })
	function command.prefix(value) return made({ "--prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.prefix, { String }, { OfGitWriteTree })
	M.write_tree = command
end

return M
