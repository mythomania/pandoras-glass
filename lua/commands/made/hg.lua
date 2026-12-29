-- Made by lua/commands/from_manuals/typed.lua from 60 sources, hg.1 to hg-version.1. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfHg = { is = "hg", words = List(String), places = List(Place) }
--: extends(OfHg, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHg })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", {  }, list)
	 end
	--: is_function(command.call, { List(OfHg) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHg })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHg })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHg })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfHg })
	function command.cwd(value) return made({ "--cwd", value.path }, { value }) end
	--: is_function(command.cwd, { Place }, { OfHg })
	function command.noninteractive() return made({ "--noninteractive" }, {}) end
	--: is_function(command.noninteractive, {  }, { OfHg })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfHg })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfHg })
	function command.color(value) return made({ "--color", words.text(value) }, {  }) end
	--: is_function(command.color, { String }, { OfHg })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfHg })
	function command.config_file(value) return made({ "--config-file", words.text(value) }, {  }) end
	--: is_function(command.config_file, { String }, { OfHg })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfHg })
	function command.debugger() return made({ "--debugger" }, {}) end
	--: is_function(command.debugger, {  }, { OfHg })
	function command.encoding(value) return made({ "--encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfHg })
	function command.encodingmode(value) return made({ "--encodingmode", words.text(value) }, {  }) end
	--: is_function(command.encodingmode, { String }, { OfHg })
	function command.traceback() return made({ "--traceback" }, {}) end
	--: is_function(command.traceback, {  }, { OfHg })
	function command.time() return made({ "--time" }, {}) end
	--: is_function(command.time, {  }, { OfHg })
	function command.profile() return made({ "--profile" }, {}) end
	--: is_function(command.profile, {  }, { OfHg })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfHg })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfHg })
	function command.hidden() return made({ "--hidden" }, {}) end
	--: is_function(command.hidden, {  }, { OfHg })
	function command.pager(value) return made({ "--pager", words.text(value) }, {  }) end
	--: is_function(command.pager, { String }, { OfHg })
	function command.f() return made({ "-f" }, {}) end
	--: is_function(command.f, {  }, { OfHg })
	function command.A() return made({ "-A" }, {}) end
	--: is_function(command.A, {  }, { OfHg })
	function command.Af() return made({ "-Af" }, {}) end
	--: is_function(command.Af, {  }, { OfHg })
	function command.after() return made({ "--after" }, {}) end
	--: is_function(command.after, {  }, { OfHg })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHg })
	function command.subrepos() return made({ "--subrepos" }, {}) end
	--: is_function(command.subrepos, {  }, { OfHg })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHg })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHg })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfHg })
	function command.plus_strictflags() return made({ "+strictflags" }, {}) end
	--: is_function(command.plus_strictflags, {  }, { OfHg })
	function command.flagname(value) return made({ "--flagname=" .. words.text(value) }, {  }) end
	--: is_function(command.flagname, { String }, { OfHg })
	function command.flagname_(value) return made({ "--flagname", words.text(value) }, {  }) end
	--: is_function(command.flagname_, { String }, { OfHg })
	function command.ffoo() return made({ "-ffoo" }, {}) end
	--: is_function(command.ffoo, {  }, { OfHg })
	function command.d(value) return made({ "-d", words.text(value) }, {  }) end
	--: is_function(command.d, { String }, { OfHg })
	function command.k(value) return made({ "-k", words.text(value) }, {  }) end
	--: is_function(command.k, { String }, { OfHg })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfHg })
	function command.u(value) return made({ "-u", words.text(value) }, {  }) end
	--: is_function(command.u, { String }, { OfHg })
	function command.b(value) return made({ "-b", words.text(value) }, {  }) end
	--: is_function(command.b, { String }, { OfHg })
	function command.P(value) return made({ "-P", words.text(value) }, {  }) end
	--: is_function(command.P, { String }, { OfHg })
	function command.l(value) return made({ "-l", words.text(value) }, {  }) end
	--: is_function(command.l, { String }, { OfHg })
	function command.apply_changes() return made({ "--apply-changes" }, {}) end
	--: is_function(command.apply_changes, {  }, { OfHg })
	function command.print_changes() return made({ "--print-changes" }, {}) end
	--: is_function(command.print_changes, {  }, { OfHg })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfHg })
	function command.edit_lines() return made({ "--edit-lines" }, {}) end
	--: is_function(command.edit_lines, {  }, { OfHg })
	function command.style(value) return made({ "--style", words.text(value) }, {  }) end
	--: is_function(command.style, { String }, { OfHg })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHg })
	function command.addremove() return made({ "--addremove" }, {}) end
	--: is_function(command.addremove, {  }, { OfHg })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfHg })
	function command.close_branch() return made({ "--close-branch" }, {}) end
	--: is_function(command.close_branch, {  }, { OfHg })
	function command.secret() return made({ "--secret" }, {}) end
	--: is_function(command.secret, {  }, { OfHg })
	function command.draft() return made({ "--draft" }, {}) end
	--: is_function(command.draft, {  }, { OfHg })
	function command.note(value) return made({ "--note", words.text(value) }, {  }) end
	--: is_function(command.note, { String }, { OfHg })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfHg })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfHg })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfHg })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfHg })
	function command.currentdate() return made({ "--currentdate" }, {}) end
	--: is_function(command.currentdate, {  }, { OfHg })
	function command.currentuser() return made({ "--currentuser" }, {}) end
	--: is_function(command.currentuser, {  }, { OfHg })
	function command.limit(value) return made({ "--limit", words.text(value) }, {  }) end
	--: is_function(command.limit, { String }, { OfHg })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHg })
	function command.check_heads() return made({ "--check-heads" }, {}) end
	--: is_function(command.check_heads, {  }, { OfHg })
	function command.tombstone(value) return made({ "--tombstone", words.text(value) }, {  }) end
	--: is_function(command.tombstone, { String }, { OfHg })
	function command.date_(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date_, { String }, { OfHg })
	function command.oldtemplate(value) return made({ "--oldtemplate", words.text(value) }, {  }) end
	--: is_function(command.oldtemplate, { String }, { OfHg })
	function command.dateformat(value) return made({ "--dateformat", words.text(value) }, {  }) end
	--: is_function(command.dateformat, { String }, { OfHg })
	function command.changesets() return made({ "--changesets" }, {}) end
	--: is_function(command.changesets, {  }, { OfHg })
	function command.sort() return made({ "--sort" }, {}) end
	--: is_function(command.sort, {  }, { OfHg })
	function command.diffstat() return made({ "--diffstat" }, {}) end
	--: is_function(command.diffstat, {  }, { OfHg })
	function command.aliases(value) return made({ "--aliases", value.path }, { value }) end
	--: is_function(command.aliases, { Place }, { OfHg })
	function command.background() return made({ "--background" }, {}) end
	--: is_function(command.background, {  }, { OfHg })
	function command.message_(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message_, { String }, { OfHg })
	function command.logfile_(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile_, { Place }, { OfHg })
	function command.date__(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date__, { String }, { OfHg })
	function command.user_(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user_, { String }, { OfHg })
	function command.branchsort() return made({ "--branchsort" }, {}) end
	--: is_function(command.branchsort, {  }, { OfHg })
	function command.datesort() return made({ "--datesort" }, {}) end
	--: is_function(command.datesort, {  }, { OfHg })
	function command.sourcesort() return made({ "--sourcesort" }, {}) end
	--: is_function(command.sourcesort, {  }, { OfHg })
	function command.closesort() return made({ "--closesort" }, {}) end
	--: is_function(command.closesort, {  }, { OfHg })
	function command.authors(value) return made({ "--authors", value.path }, { value }) end
	--: is_function(command.authors, { Place }, { OfHg })
	function command.source_type(value) return made({ "--source-type", words.text(value) }, {  }) end
	--: is_function(command.source_type, { String }, { OfHg })
	function command.dest_type(value) return made({ "--dest-type", words.text(value) }, {  }) end
	--: is_function(command.dest_type, { String }, { OfHg })
	function command.authormap(value) return made({ "--authormap", value.path }, { value }) end
	--: is_function(command.authormap, { Place }, { OfHg })
	function command.filemap(value) return made({ "--filemap", value.path }, { value }) end
	--: is_function(command.filemap, { Place }, { OfHg })
	function command.full() return made({ "--full" }, {}) end
	--: is_function(command.full, {  }, { OfHg })
	function command.splicemap(value) return made({ "--splicemap", value.path }, { value }) end
	--: is_function(command.splicemap, { Place }, { OfHg })
	function command.branchmap(value) return made({ "--branchmap", value.path }, { value }) end
	--: is_function(command.branchmap, { Place }, { OfHg })
	function command.program(value) return made({ "--program", words.text(value) }, {  }) end
	--: is_function(command.program, { String }, { OfHg })
	function command.option(value) return made({ "--option", words.text(value) }, {  }) end
	--: is_function(command.option, { String }, { OfHg })
	function command.from(value) return made({ "--from", words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfHg })
	function command.to(value) return made({ "--to", words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfHg })
	function command.change(value) return made({ "--change", words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfHg })
	function command.per_file() return made({ "--per-file" }, {}) end
	--: is_function(command.per_file, {  }, { OfHg })
	function command.confirm() return made({ "--confirm" }, {}) end
	--: is_function(command.confirm, {  }, { OfHg })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfHg })
	function command.import_marks(value) return made({ "--import-marks", value.path }, { value }) end
	--: is_function(command.import_marks, { Place }, { OfHg })
	function command.export_marks(value) return made({ "--export-marks", value.path }, { value }) end
	--: is_function(command.export_marks, { Place }, { OfHg })
	function command.authormap_(value) return made({ "--authormap", value.path }, { value }) end
	--: is_function(command.authormap_, { Place }, { OfHg })
	function command.force_editor() return made({ "--force-editor" }, {}) end
	--: is_function(command.force_editor, {  }, { OfHg })
	function command.switch_parent() return made({ "--switch-parent" }, {}) end
	--: is_function(command.switch_parent, {  }, { OfHg })
	function command.message__(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message__, { String }, { OfHg })
	function command.logfile__(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile__, { Place }, { OfHg })
	function command.date___(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date___, { String }, { OfHg })
	function command.user__(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user__, { String }, { OfHg })
	function command.ssh(value) return made({ "--ssh", words.text(value) }, {  }) end
	--: is_function(command.ssh, { String }, { OfHg })
	function command.remotecmd(value) return made({ "--remotecmd", words.text(value) }, {  }) end
	--: is_function(command.remotecmd, { String }, { OfHg })
	function command.insecure() return made({ "--insecure" }, {}) end
	--: is_function(command.insecure, {  }, { OfHg })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfHg })
	function command.base(value) return made({ "--base", words.text(value) }, {  }) end
	--: is_function(command.base, { String }, { OfHg })
	function command.source(value) return made({ "--source", words.text(value) }, {  }) end
	--: is_function(command.source, { String }, { OfHg })
	function command.working_dir() return made({ "--working-dir" }, {}) end
	--: is_function(command.working_dir, {  }, { OfHg })
	function command.whole() return made({ "--whole" }, {}) end
	--: is_function(command.whole, {  }, { OfHg })
	function command.local_() return made({ "--local" }, {}) end
	--: is_function(command.local_, {  }, { OfHg })
	function command.force_() return made({ "--force" }, {}) end
	--: is_function(command.force_, {  }, { OfHg })
	function command.no_commit() return made({ "--no-commit" }, {}) end
	--: is_function(command.no_commit, {  }, { OfHg })
	function command.key(value) return made({ "--key", words.text(value) }, {  }) end
	--: is_function(command.key, { String }, { OfHg })
	function command.message___(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message___, { String }, { OfHg })
	function command.edit_() return made({ "--edit" }, {}) end
	--: is_function(command.edit_, {  }, { OfHg })
	function command.date____(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date____, { String }, { OfHg })
	function command.user___(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user___, { String }, { OfHg })
	function command.follow() return made({ "--follow" }, {}) end
	--: is_function(command.follow, {  }, { OfHg })
	function command.follow_first() return made({ "--follow-first" }, {}) end
	--: is_function(command.follow_first, {  }, { OfHg })
	function command.date_____(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date_____, { String }, { OfHg })
	function command.copies() return made({ "--copies" }, {}) end
	--: is_function(command.copies, {  }, { OfHg })
	function command.keyword(value) return made({ "--keyword", words.text(value) }, {  }) end
	--: is_function(command.keyword, { String }, { OfHg })
	function command.removed() return made({ "--removed" }, {}) end
	--: is_function(command.removed, {  }, { OfHg })
	function command.only_merges() return made({ "--only-merges" }, {}) end
	--: is_function(command.only_merges, {  }, { OfHg })
	function command.user____(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user____, { String }, { OfHg })
	function command.only_branch(value) return made({ "--only-branch", words.text(value) }, {  }) end
	--: is_function(command.only_branch, { String }, { OfHg })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfHg })
	function command.prune(value) return made({ "--prune", words.text(value) }, {  }) end
	--: is_function(command.prune, { String }, { OfHg })
	function command.patch_() return made({ "--patch" }, {}) end
	--: is_function(command.patch_, {  }, { OfHg })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfHg })
	function command.limit_(value) return made({ "--limit", words.number(value) }, {  }) end
	--: is_function(command.limit_, { Number }, { OfHg })
	function command.no_merges() return made({ "--no-merges" }, {}) end
	--: is_function(command.no_merges, {  }, { OfHg })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfHg })
	function command.graph() return made({ "--graph" }, {}) end
	--: is_function(command.graph, {  }, { OfHg })
	function command.limit__(value) return made({ "--limit", words.number(value) }, {  }) end
	--: is_function(command.limit__, { Number }, { OfHg })
	function command.commands(value) return made({ "--commands", value.path }, { value }) end
	--: is_function(command.commands, { Place }, { OfHg })
	function command.continue() return made({ "--continue" }, {}) end
	--: is_function(command.continue, {  }, { OfHg })
	function command.edit_plan() return made({ "--edit-plan" }, {}) end
	--: is_function(command.edit_plan, {  }, { OfHg })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfHg })
	function command.abort() return made({ "--abort" }, {}) end
	--: is_function(command.abort, {  }, { OfHg })
	function command.outgoing() return made({ "--outgoing" }, {}) end
	--: is_function(command.outgoing, {  }, { OfHg })
	function command.force__() return made({ "--force" }, {}) end
	--: is_function(command.force__, {  }, { OfHg })
	function command.commits() return made({ "--commits" }, {}) end
	--: is_function(command.commits, {  }, { OfHg })
	function command.patch__() return made({ "--patch" }, {}) end
	--: is_function(command.patch__, {  }, { OfHg })
	function command.limit___(value) return made({ "--limit", words.number(value) }, {  }) end
	--: is_function(command.limit___, { Number }, { OfHg })
	function command.default() return made({ "--default" }, {}) end
	--: is_function(command.default, {  }, { OfHg })
	function command.rcfile(value) return made({ "--rcfile", value.path }, { value }) end
	--: is_function(command.rcfile, { Place }, { OfHg })
	function command.all_() return made({ "--all" }, {}) end
	--: is_function(command.all_, {  }, { OfHg })
	function command.ignore() return made({ "--ignore" }, {}) end
	--: is_function(command.ignore, {  }, { OfHg })
	function command.unknown() return made({ "--unknown" }, {}) end
	--: is_function(command.unknown, {  }, { OfHg })
	function command.size(value) return made({ "--size", words.text(value) }, {  }) end
	--: is_function(command.size, { String }, { OfHg })
	function command.to_normal() return made({ "--to-normal" }, {}) end
	--: is_function(command.to_normal, {  }, { OfHg })
	function command.ssh_(value) return made({ "--ssh", words.text(value) }, {  }) end
	--: is_function(command.ssh_, { String }, { OfHg })
	function command.pull() return made({ "--pull" }, {}) end
	--: is_function(command.pull, {  }, { OfHg })
	function command.noupdate() return made({ "--noupdate" }, {}) end
	--: is_function(command.noupdate, {  }, { OfHg })
	function command.uncompressed() return made({ "--uncompressed" }, {}) end
	--: is_function(command.uncompressed, {  }, { OfHg })
	function command.patches(value) return made({ "--patches", words.text(value) }, {  }) end
	--: is_function(command.patches, { String }, { OfHg })
	function command.ssh__(value) return made({ "--ssh", words.text(value) }, {  }) end
	--: is_function(command.ssh__, { String }, { OfHg })
	function command.create_repo() return made({ "--create-repo" }, {}) end
	--: is_function(command.create_repo, {  }, { OfHg })
	function command.addremove_() return made({ "--addremove" }, {}) end
	--: is_function(command.addremove_, {  }, { OfHg })
	function command.amend() return made({ "--amend" }, {}) end
	--: is_function(command.amend, {  }, { OfHg })
	function command.edit__() return made({ "--edit" }, {}) end
	--: is_function(command.edit__, {  }, { OfHg })
	function command.force_close_branch() return made({ "--force-close-branch" }, {}) end
	--: is_function(command.force_close_branch, {  }, { OfHg })
	function command.message____(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message____, { String }, { OfHg })
	function command.logfile___(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile___, { Place }, { OfHg })
	function command.date______(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date______, { String }, { OfHg })
	function command.user_____(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user_____, { String }, { OfHg })
	function command.edit___() return made({ "--edit" }, {}) end
	--: is_function(command.edit___, {  }, { OfHg })
	function command.force___() return made({ "--force" }, {}) end
	--: is_function(command.force___, {  }, { OfHg })
	function command.user______(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user______, { String }, { OfHg })
	function command.date_______(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date_______, { String }, { OfHg })
	function command.message_____(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message_____, { String }, { OfHg })
	function command.logfile____(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile____, { Place }, { OfHg })
	function command.edit____() return made({ "--edit" }, {}) end
	--: is_function(command.edit____, {  }, { OfHg })
	function command.short() return made({ "--short" }, {}) end
	--: is_function(command.short, {  }, { OfHg })
	function command.user_______(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user_______, { String }, { OfHg })
	function command.date________(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date________, { String }, { OfHg })
	function command.message______(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message______, { String }, { OfHg })
	function command.logfile_____(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile_____, { Place }, { OfHg })
	function command.edit_____() return made({ "--edit" }, {}) end
	--: is_function(command.edit_____, {  }, { OfHg })
	function command.keep_() return made({ "--keep" }, {}) end
	--: is_function(command.keep_, {  }, { OfHg })
	function command.message_______(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message_______, { String }, { OfHg })
	function command.logfile______(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile______, { Place }, { OfHg })
	function command.last() return made({ "--last" }, {}) end
	--: is_function(command.last, {  }, { OfHg })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfHg })
	function command.keep__() return made({ "--keep" }, {}) end
	--: is_function(command.keep__, {  }, { OfHg })
	function command.applied() return made({ "--applied" }, {}) end
	--: is_function(command.applied, {  }, { OfHg })
	function command.keep_changes() return made({ "--keep-changes" }, {}) end
	--: is_function(command.keep_changes, {  }, { OfHg })
	function command.force____() return made({ "--force" }, {}) end
	--: is_function(command.force____, {  }, { OfHg })
	function command.no_backup() return made({ "--no-backup" }, {}) end
	--: is_function(command.no_backup, {  }, { OfHg })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfHg })
	function command.none() return made({ "--none" }, {}) end
	--: is_function(command.none, {  }, { OfHg })
	function command.summary_() return made({ "--summary" }, {}) end
	--: is_function(command.summary_, {  }, { OfHg })
	function command.all__() return made({ "--all" }, {}) end
	--: is_function(command.all__, {  }, { OfHg })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfHg })
	function command.force_____() return made({ "--force" }, {}) end
	--: is_function(command.force_____, {  }, { OfHg })
	function command.summary__() return made({ "--summary" }, {}) end
	--: is_function(command.summary__, {  }, { OfHg })
	function command.force______() return made({ "--force" }, {}) end
	--: is_function(command.force______, {  }, { OfHg })
	function command.exact() return made({ "--exact" }, {}) end
	--: is_function(command.exact, {  }, { OfHg })
	function command.list_() return made({ "--list" }, {}) end
	--: is_function(command.list_, {  }, { OfHg })
	function command.all___() return made({ "--all" }, {}) end
	--: is_function(command.all___, {  }, { OfHg })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfHg })
	function command.name_(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name_, { String }, { OfHg })
	function command.move() return made({ "--move" }, {}) end
	--: is_function(command.move, {  }, { OfHg })
	function command.list__() return made({ "--list" }, {}) end
	--: is_function(command.list__, {  }, { OfHg })
	function command.active() return made({ "--active" }, {}) end
	--: is_function(command.active, {  }, { OfHg })
	function command.create() return made({ "--create" }, {}) end
	--: is_function(command.create, {  }, { OfHg })
	function command.rename() return made({ "--rename" }, {}) end
	--: is_function(command.rename, {  }, { OfHg })
	function command.delete() return made({ "--delete" }, {}) end
	--: is_function(command.delete, {  }, { OfHg })
	function command.purge() return made({ "--purge" }, {}) end
	--: is_function(command.purge, {  }, { OfHg })
	function command.delete_() return made({ "--delete" }, {}) end
	--: is_function(command.delete_, {  }, { OfHg })
	function command.update() return made({ "--update" }, {}) end
	--: is_function(command.update, {  }, { OfHg })
	function command.copy() return made({ "--copy" }, {}) end
	--: is_function(command.copy, {  }, { OfHg })
	function command.name__(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name__, { String }, { OfHg })
	function command.empty() return made({ "--empty" }, {}) end
	--: is_function(command.empty, {  }, { OfHg })
	function command.force_______() return made({ "--force" }, {}) end
	--: is_function(command.force_______, {  }, { OfHg })
	function command.message________(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message________, { String }, { OfHg })
	function command.logfile_______(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile_______, { Place }, { OfHg })
	function command.none_() return made({ "--none" }, {}) end
	--: is_function(command.none_, {  }, { OfHg })
	function command.series() return made({ "--series" }, {}) end
	--: is_function(command.series, {  }, { OfHg })
	function command.pop() return made({ "--pop" }, {}) end
	--: is_function(command.pop, {  }, { OfHg })
	function command.reapply() return made({ "--reapply" }, {}) end
	--: is_function(command.reapply, {  }, { OfHg })
	function command.missing() return made({ "--missing" }, {}) end
	--: is_function(command.missing, {  }, { OfHg })
	function command.summary___() return made({ "--summary" }, {}) end
	--: is_function(command.summary___, {  }, { OfHg })
	function command.summary____() return made({ "--summary" }, {}) end
	--: is_function(command.summary____, {  }, { OfHg })
	function command.first() return made({ "--first" }, {}) end
	--: is_function(command.first, {  }, { OfHg })
	function command.summary_____() return made({ "--summary" }, {}) end
	--: is_function(command.summary_____, {  }, { OfHg })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfHg })
	function command.binary() return made({ "--binary" }, {}) end
	--: is_function(command.binary, {  }, { OfHg })
	function command.nodates() return made({ "--nodates" }, {}) end
	--: is_function(command.nodates, {  }, { OfHg })
	function command.noprefix() return made({ "--noprefix" }, {}) end
	--: is_function(command.noprefix, {  }, { OfHg })
	function command.show_function() return made({ "--show-function" }, {}) end
	--: is_function(command.show_function, {  }, { OfHg })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfHg })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfHg })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfHg })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfHg })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfHg })
	function command.unified(value) return made({ "--unified", words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfHg })
	function command.root(value) return made({ "--root", value.path }, { value }) end
	--: is_function(command.root, { Place }, { OfHg })
	function command.existing() return made({ "--existing" }, {}) end
	--: is_function(command.existing, {  }, { OfHg })
	function command.name___(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name___, { String }, { OfHg })
	function command.force________() return made({ "--force" }, {}) end
	--: is_function(command.force________, {  }, { OfHg })
	function command.push() return made({ "--push" }, {}) end
	--: is_function(command.push, {  }, { OfHg })
	function command.addinclude(value) return made({ "--addinclude", words.text(value) }, {  }) end
	--: is_function(command.addinclude, { String }, { OfHg })
	function command.removeinclude(value) return made({ "--removeinclude", words.text(value) }, {  }) end
	--: is_function(command.removeinclude, { String }, { OfHg })
	function command.auto_remove_includes() return made({ "--auto-remove-includes" }, {}) end
	--: is_function(command.auto_remove_includes, {  }, { OfHg })
	function command.addexclude(value) return made({ "--addexclude", words.text(value) }, {  }) end
	--: is_function(command.addexclude, { String }, { OfHg })
	function command.import_rules(value) return made({ "--import-rules", words.text(value) }, {  }) end
	--: is_function(command.import_rules, { String }, { OfHg })
	function command.removeexclude(value) return made({ "--removeexclude", words.text(value) }, {  }) end
	--: is_function(command.removeexclude, { String }, { OfHg })
	function command.clear() return made({ "--clear" }, {}) end
	--: is_function(command.clear, {  }, { OfHg })
	function command.force_delete_local_changes() return made({ "--force-delete-local-changes" }, {}) end
	--: is_function(command.force_delete_local_changes, {  }, { OfHg })
	function command.backup() return made({ "--backup" }, {}) end
	--: is_function(command.backup, {  }, { OfHg })
	function command.update_working_copy() return made({ "--update-working-copy" }, {}) end
	--: is_function(command.update_working_copy, {  }, { OfHg })
	function command.ssh___(value) return made({ "--ssh", words.text(value) }, {  }) end
	--: is_function(command.ssh___, { String }, { OfHg })
	function command.plain() return made({ "--plain" }, {}) end
	--: is_function(command.plain, {  }, { OfHg })
	function command.outgoing_() return made({ "--outgoing" }, {}) end
	--: is_function(command.outgoing_, {  }, { OfHg })
	function command.bundle() return made({ "--bundle" }, {}) end
	--: is_function(command.bundle, {  }, { OfHg })
	function command.bookmark(value) return made({ "--bookmark", words.text(value) }, {  }) end
	--: is_function(command.bookmark, { String }, { OfHg })
	function command.bundlename(value) return made({ "--bundlename", words.text(value) }, {  }) end
	--: is_function(command.bundlename, { String }, { OfHg })
	function command.intro() return made({ "--intro" }, {}) end
	--: is_function(command.intro, {  }, { OfHg })
	function command.body() return made({ "--body" }, {}) end
	--: is_function(command.body, {  }, { OfHg })
	function command.attach() return made({ "--attach" }, {}) end
	--: is_function(command.attach, {  }, { OfHg })
	function command.inline() return made({ "--inline" }, {}) end
	--: is_function(command.inline, {  }, { OfHg })
	function command.bcc(value) return made({ "--bcc", words.text(value) }, {  }) end
	--: is_function(command.bcc, { String }, { OfHg })
	function command.cc(value) return made({ "--cc", words.text(value) }, {  }) end
	--: is_function(command.cc, { String }, { OfHg })
	function command.diffstat_() return made({ "--diffstat" }, {}) end
	--: is_function(command.diffstat_, {  }, { OfHg })
	function command.desc(value) return made({ "--desc", value.path }, { value }) end
	--: is_function(command.desc, { Place }, { OfHg })
	function command.from_(value) return made({ "--from", words.text(value) }, {  }) end
	--: is_function(command.from_, { String }, { OfHg })
	function command.test() return made({ "--test" }, {}) end
	--: is_function(command.test, {  }, { OfHg })
	function command.mbox(value) return made({ "--mbox", value.path }, { value }) end
	--: is_function(command.mbox, { Place }, { OfHg })
	function command.reply_to(value) return made({ "--reply-to", words.text(value) }, {  }) end
	--: is_function(command.reply_to, { String }, { OfHg })
	function command.subject(value) return made({ "--subject", words.text(value) }, {  }) end
	--: is_function(command.subject, { String }, { OfHg })
	function command.in_reply_to(value) return made({ "--in-reply-to", words.text(value) }, {  }) end
	--: is_function(command.in_reply_to, { String }, { OfHg })
	function command.flag(value) return made({ "--flag", words.text(value) }, {  }) end
	--: is_function(command.flag, { String }, { OfHg })
	function command.to_(value) return made({ "--to", words.text(value) }, {  }) end
	--: is_function(command.to_, { String }, { OfHg })
	function command.ssh____(value) return made({ "--ssh", words.text(value) }, {  }) end
	--: is_function(command.ssh____, { String }, { OfHg })
	function command.stack() return made({ "--stack" }, {}) end
	--: is_function(command.stack, {  }, { OfHg })
	function command.test_vcr(value) return made({ "--test-vcr", words.text(value) }, {  }) end
	--: is_function(command.test_vcr, { String }, { OfHg })
	function command.reviewer(value) return made({ "--reviewer", words.text(value) }, {  }) end
	--: is_function(command.reviewer, { String }, { OfHg })
	function command.blocker(value) return made({ "--blocker", words.text(value) }, {  }) end
	--: is_function(command.blocker, { String }, { OfHg })
	function command.comment(value) return made({ "--comment", words.text(value) }, {  }) end
	--: is_function(command.comment, { String }, { OfHg })
	function command.fold() return made({ "--fold" }, {}) end
	--: is_function(command.fold, {  }, { OfHg })
	function command.accept() return made({ "--accept" }, {}) end
	--: is_function(command.accept, {  }, { OfHg })
	function command.reject() return made({ "--reject" }, {}) end
	--: is_function(command.reject, {  }, { OfHg })
	function command.request_review() return made({ "--request-review" }, {}) end
	--: is_function(command.request_review, {  }, { OfHg })
	function command.abandon() return made({ "--abandon" }, {}) end
	--: is_function(command.abandon, {  }, { OfHg })
	function command.reclaim() return made({ "--reclaim" }, {}) end
	--: is_function(command.reclaim, {  }, { OfHg })
	function command.close() return made({ "--close" }, {}) end
	--: is_function(command.close, {  }, { OfHg })
	function command.reopen() return made({ "--reopen" }, {}) end
	--: is_function(command.reopen, {  }, { OfHg })
	function command.plan_changes() return made({ "--plan-changes" }, {}) end
	--: is_function(command.plan_changes, {  }, { OfHg })
	function command.resign() return made({ "--resign" }, {}) end
	--: is_function(command.resign, {  }, { OfHg })
	function command.commandeer() return made({ "--commandeer" }, {}) end
	--: is_function(command.commandeer, {  }, { OfHg })
	function command.comment_(value) return made({ "--comment", words.text(value) }, {  }) end
	--: is_function(command.comment_, { String }, { OfHg })
	function command.source_(value) return made({ "--source", words.text(value) }, {  }) end
	--: is_function(command.source_, { String }, { OfHg })
	function command.base_(value) return made({ "--base", words.text(value) }, {  }) end
	--: is_function(command.base_, { String }, { OfHg })
	function command.dest(value) return made({ "--dest", words.text(value) }, {  }) end
	--: is_function(command.dest, { String }, { OfHg })
	function command.collapse() return made({ "--collapse" }, {}) end
	--: is_function(command.collapse, {  }, { OfHg })
	function command.message_________(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message_________, { String }, { OfHg })
	function command.edit______() return made({ "--edit" }, {}) end
	--: is_function(command.edit______, {  }, { OfHg })
	function command.logfile________(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile________, { Place }, { OfHg })
	function command.keep___() return made({ "--keep" }, {}) end
	--: is_function(command.keep___, {  }, { OfHg })
	function command.keepbranches() return made({ "--keepbranches" }, {}) end
	--: is_function(command.keepbranches, {  }, { OfHg })
	function command.detach() return made({ "--detach" }, {}) end
	--: is_function(command.detach, {  }, { OfHg })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfHg })
	function command.stop() return made({ "--stop" }, {}) end
	--: is_function(command.stop, {  }, { OfHg })
	function command.continue_() return made({ "--continue" }, {}) end
	--: is_function(command.continue_, {  }, { OfHg })
	function command.abort_() return made({ "--abort" }, {}) end
	--: is_function(command.abort_, {  }, { OfHg })
	function command.auto_orphans(value) return made({ "--auto-orphans", words.text(value) }, {  }) end
	--: is_function(command.auto_orphans, { String }, { OfHg })
	function command.addremove__() return made({ "--addremove" }, {}) end
	--: is_function(command.addremove__, {  }, { OfHg })
	function command.edit_______() return made({ "--edit" }, {}) end
	--: is_function(command.edit_______, {  }, { OfHg })
	function command.message__________(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message__________, { String }, { OfHg })
	function command.logfile_________(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile_________, { Place }, { OfHg })
	function command.date_________(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date_________, { String }, { OfHg })
	function command.user________(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user________, { String }, { OfHg })
	function command.ignore_all_space_() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space_, {  }, { OfHg })
	function command.ignore_space_change_() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change_, {  }, { OfHg })
	function command.check() return made({ "--check" }, {}) end
	--: is_function(command.check, {  }, { OfHg })
	function command.list___() return made({ "--list" }, {}) end
	--: is_function(command.list___, {  }, { OfHg })
	function command.repack() return made({ "--repack" }, {}) end
	--: is_function(command.repack, {  }, { OfHg })
	function command.base__(value) return made({ "--base", words.text(value) }, {  }) end
	--: is_function(command.base__, { String }, { OfHg })
	function command.incremental() return made({ "--incremental" }, {}) end
	--: is_function(command.incremental, {  }, { OfHg })
	function command.packsonly() return made({ "--packsonly" }, {}) end
	--: is_function(command.packsonly, {  }, { OfHg })
	function command.decompress() return made({ "--decompress" }, {}) end
	--: is_function(command.decompress, {  }, { OfHg })
	function command.noupdate_() return made({ "--noupdate" }, {}) end
	--: is_function(command.noupdate_, {  }, { OfHg })
	function command.bookmarks() return made({ "--bookmarks" }, {}) end
	--: is_function(command.bookmarks, {  }, { OfHg })
	function command.relative() return made({ "--relative" }, {}) end
	--: is_function(command.relative, {  }, { OfHg })
	function command.rebase() return made({ "--rebase" }, {}) end
	--: is_function(command.rebase, {  }, { OfHg })
	function command.date__________(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date__________, { String }, { OfHg })
	function command.user_________(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user_________, { String }, { OfHg })
	function command.force_________() return made({ "--force" }, {}) end
	--: is_function(command.force_________, {  }, { OfHg })
	function command.nobackup() return made({ "--nobackup" }, {}) end
	--: is_function(command.nobackup, {  }, { OfHg })
	function command.keep____() return made({ "--keep" }, {}) end
	--: is_function(command.keep____, {  }, { OfHg })
	function command.bookmark_(value) return made({ "--bookmark", words.text(value) }, {  }) end
	--: is_function(command.bookmark_, { String }, { OfHg })
	function command.soft() return made({ "--soft" }, {}) end
	--: is_function(command.soft, {  }, { OfHg })
	function command.permit_empty_revset() return made({ "--permit-empty-revset" }, {}) end
	--: is_function(command.permit_empty_revset, {  }, { OfHg })
	function command.source__(value) return made({ "--source", words.text(value) }, {  }) end
	--: is_function(command.source__, { String }, { OfHg })
	function command.branch_(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch_, { String }, { OfHg })
	function command.all____() return made({ "--all" }, {}) end
	--: is_function(command.all____, {  }, { OfHg })
	function command.prune_(value) return made({ "--prune", words.text(value) }, {  }) end
	--: is_function(command.prune_, { String }, { OfHg })
	function command.merge_(value) return made({ "--merge", words.text(value) }, {  }) end
	--: is_function(command.merge_, { String }, { OfHg })
	function command.parent(value) return made({ "--parent", words.text(value) }, {  }) end
	--: is_function(command.parent, { String }, { OfHg })
	function command.edit________() return made({ "--edit" }, {}) end
	--: is_function(command.edit________, {  }, { OfHg })
	function command.log() return made({ "--log" }, {}) end
	--: is_function(command.log, {  }, { OfHg })
	function command.continue__() return made({ "--continue" }, {}) end
	--: is_function(command.continue__, {  }, { OfHg })
	function command.filter(value) return made({ "--filter", words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfHg })
	function command.allow_dirty_working_copy() return made({ "--allow-dirty-working-copy" }, {}) end
	--: is_function(command.allow_dirty_working_copy, {  }, { OfHg })
	function command.note_(value) return made({ "--note", words.text(value) }, {  }) end
	--: is_function(command.note_, { String }, { OfHg })
	function command.message___________(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message___________, { String }, { OfHg })
	function command.logfile__________(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile__________, { Place }, { OfHg })
	function command.date___________(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date___________, { String }, { OfHg })
	function command.user__________(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user__________, { String }, { OfHg })
	M.itself = command
end

--: OfHgAbort = { is = "hg abort", words = List(String), places = List(Place) }
--: extends(OfHgAbort, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg abort", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgAbort })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "abort" }, list)
	 end
	--: is_function(command.call, { List(OfHgAbort) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgAbort })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgAbort })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgAbort })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfHgAbort })
	M.abort = command
end

--: OfHgAdd = { is = "hg add", words = List(String), places = List(Place) }
--: extends(OfHgAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "add" }, list)
	 end
	--: is_function(command.call, { List(OfHgAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgAdd })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgAdd })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgAdd })
	function command.subrepos() return made({ "--subrepos" }, {}) end
	--: is_function(command.subrepos, {  }, { OfHgAdd })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfHgAdd })
	M.add = command
end

--: OfHgAddremove = { is = "hg addremove", words = List(String), places = List(Place) }
--: extends(OfHgAddremove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg addremove", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgAddremove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "addremove" }, list)
	 end
	--: is_function(command.call, { List(OfHgAddremove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgAddremove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgAddremove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgAddremove })
	function command.similarity(value) return made({ "--similarity", words.text(value) }, {  }) end
	--: is_function(command.similarity, { String }, { OfHgAddremove })
	function command.subrepos() return made({ "--subrepos" }, {}) end
	--: is_function(command.subrepos, {  }, { OfHgAddremove })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgAddremove })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgAddremove })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfHgAddremove })
	M.addremove = command
end

--: OfHgAnnotate = { is = "hg annotate", words = List(String), places = List(Place) }
--: extends(OfHgAnnotate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg annotate", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgAnnotate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "annotate" }, list)
	 end
	--: is_function(command.call, { List(OfHgAnnotate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgAnnotate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgAnnotate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgAnnotate })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgAnnotate })
	function command.follow() return made({ "--follow" }, {}) end
	--: is_function(command.follow, {  }, { OfHgAnnotate })
	function command.no_follow() return made({ "--no-follow" }, {}) end
	--: is_function(command.no_follow, {  }, { OfHgAnnotate })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfHgAnnotate })
	function command.user() return made({ "--user" }, {}) end
	--: is_function(command.user, {  }, { OfHgAnnotate })
	function command.file() return made({ "--file" }, {}) end
	--: is_function(command.file, {  }, { OfHgAnnotate })
	function command.date() return made({ "--date" }, {}) end
	--: is_function(command.date, {  }, { OfHgAnnotate })
	function command.number() return made({ "--number" }, {}) end
	--: is_function(command.number, {  }, { OfHgAnnotate })
	function command.changeset() return made({ "--changeset" }, {}) end
	--: is_function(command.changeset, {  }, { OfHgAnnotate })
	function command.line_number() return made({ "--line-number" }, {}) end
	--: is_function(command.line_number, {  }, { OfHgAnnotate })
	function command.skip(value) return made({ "--skip", words.text(value) }, {  }) end
	--: is_function(command.skip, { String }, { OfHgAnnotate })
	function command.line_range(value) return made({ "--line-range", words.text(value) }, {  }) end
	--: is_function(command.line_range, { String }, { OfHgAnnotate })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfHgAnnotate })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfHgAnnotate })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfHgAnnotate })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfHgAnnotate })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgAnnotate })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgAnnotate })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgAnnotate })
	M.annotate = command
end

--: OfHgArchive = { is = "hg archive", words = List(String), places = List(Place) }
--: extends(OfHgArchive, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg archive", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgArchive })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "archive" }, list)
	 end
	--: is_function(command.call, { List(OfHgArchive) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgArchive })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgArchive })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgArchive })
	function command.no_decode() return made({ "--no-decode" }, {}) end
	--: is_function(command.no_decode, {  }, { OfHgArchive })
	function command.prefix(value) return made({ "--prefix", words.text(value) }, {  }) end
	--: is_function(command.prefix, { String }, { OfHgArchive })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgArchive })
	function command.type(value) return made({ "--type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfHgArchive })
	function command.subrepos() return made({ "--subrepos" }, {}) end
	--: is_function(command.subrepos, {  }, { OfHgArchive })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgArchive })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgArchive })
	M.archive = command
end

--: OfHgBackout = { is = "hg backout", words = List(String), places = List(Place) }
--: extends(OfHgBackout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg backout", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgBackout })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "backout" }, list)
	 end
	--: is_function(command.call, { List(OfHgBackout) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgBackout })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgBackout })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgBackout })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfHgBackout })
	function command.commit() return made({ "--commit" }, {}) end
	--: is_function(command.commit, {  }, { OfHgBackout })
	function command.no_commit() return made({ "--no-commit" }, {}) end
	--: is_function(command.no_commit, {  }, { OfHgBackout })
	function command.parent(value) return made({ "--parent", words.text(value) }, {  }) end
	--: is_function(command.parent, { String }, { OfHgBackout })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgBackout })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfHgBackout })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfHgBackout })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgBackout })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgBackout })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfHgBackout })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfHgBackout })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfHgBackout })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfHgBackout })
	M.backout = command
end

--: OfHgBisect = { is = "hg bisect", words = List(String), places = List(Place) }
--: extends(OfHgBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg bisect", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgBisect })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "bisect" }, list)
	 end
	--: is_function(command.call, { List(OfHgBisect) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgBisect })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgBisect })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgBisect })
	function command.reset() return made({ "--reset" }, {}) end
	--: is_function(command.reset, {  }, { OfHgBisect })
	function command.good() return made({ "--good" }, {}) end
	--: is_function(command.good, {  }, { OfHgBisect })
	function command.bad() return made({ "--bad" }, {}) end
	--: is_function(command.bad, {  }, { OfHgBisect })
	function command.skip() return made({ "--skip" }, {}) end
	--: is_function(command.skip, {  }, { OfHgBisect })
	function command.extend() return made({ "--extend" }, {}) end
	--: is_function(command.extend, {  }, { OfHgBisect })
	function command.command(value) return made({ "--command", words.text(value) }, {  }) end
	--: is_function(command.command, { String }, { OfHgBisect })
	function command.noupdate() return made({ "--noupdate" }, {}) end
	--: is_function(command.noupdate, {  }, { OfHgBisect })
	M.bisect = command
end

--: OfHgBook = { is = "hg book", words = List(String), places = List(Place) }
--: extends(OfHgBook, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg book", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgBook })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "book" }, list)
	 end
	--: is_function(command.call, { List(OfHgBook) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgBook })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgBook })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgBook })
	function command.r() return made({ "-r" }, {}) end
	--: is_function(command.r, {  }, { OfHgBook })
	M.book = command
end

--: OfHgBookmarks = { is = "hg bookmarks", words = List(String), places = List(Place) }
--: extends(OfHgBookmarks, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg bookmarks", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgBookmarks })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "bookmarks" }, list)
	 end
	--: is_function(command.call, { List(OfHgBookmarks) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgBookmarks })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgBookmarks })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgBookmarks })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgBookmarks })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgBookmarks })
	function command.delete() return made({ "--delete" }, {}) end
	--: is_function(command.delete, {  }, { OfHgBookmarks })
	function command.rename(value) return made({ "--rename", words.text(value) }, {  }) end
	--: is_function(command.rename, { String }, { OfHgBookmarks })
	function command.inactive() return made({ "--inactive" }, {}) end
	--: is_function(command.inactive, {  }, { OfHgBookmarks })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfHgBookmarks })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgBookmarks })
	M.bookmarks = command
end

--: OfHgBranch = { is = "hg branch", words = List(String), places = List(Place) }
--: extends(OfHgBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg branch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgBranch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "branch" }, list)
	 end
	--: is_function(command.call, { List(OfHgBranch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgBranch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgBranch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgBranch })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgBranch })
	function command.clean() return made({ "--clean" }, {}) end
	--: is_function(command.clean, {  }, { OfHgBranch })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgBranch })
	M.branch = command
end

--: OfHgBranches = { is = "hg branches", words = List(String), places = List(Place) }
--: extends(OfHgBranches, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg branches", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgBranches })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "branches" }, list)
	 end
	--: is_function(command.call, { List(OfHgBranches) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgBranches })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgBranches })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgBranches })
	function command.active() return made({ "--active" }, {}) end
	--: is_function(command.active, {  }, { OfHgBranches })
	function command.closed() return made({ "--closed" }, {}) end
	--: is_function(command.closed, {  }, { OfHgBranches })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgBranches })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgBranches })
	M.branches = command
end

--: OfHgBundle = { is = "hg bundle", words = List(String), places = List(Place) }
--: extends(OfHgBundle, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg bundle", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgBundle })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "bundle" }, list)
	 end
	--: is_function(command.call, { List(OfHgBundle) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgBundle })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgBundle })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgBundle })
	function command.exact() return made({ "--exact" }, {}) end
	--: is_function(command.exact, {  }, { OfHgBundle })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgBundle })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgBundle })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfHgBundle })
	function command.base(value) return made({ "--base", words.text(value) }, {  }) end
	--: is_function(command.base, { String }, { OfHgBundle })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfHgBundle })
	function command.type(value) return made({ "--type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfHgBundle })
	function command.ssh(value) return made({ "--ssh", words.text(value) }, {  }) end
	--: is_function(command.ssh, { String }, { OfHgBundle })
	function command.remotecmd(value) return made({ "--remotecmd", words.text(value) }, {  }) end
	--: is_function(command.remotecmd, { String }, { OfHgBundle })
	function command.insecure() return made({ "--insecure" }, {}) end
	--: is_function(command.insecure, {  }, { OfHgBundle })
	M.bundle = command
end

--: OfHgCat = { is = "hg cat", words = List(String), places = List(Place) }
--: extends(OfHgCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg cat", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgCat })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "cat" }, list)
	 end
	--: is_function(command.call, { List(OfHgCat) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgCat })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgCat })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgCat })
	function command.output(value) return made({ "--output", words.text(value) }, {  }) end
	--: is_function(command.output, { String }, { OfHgCat })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgCat })
	function command.decode() return made({ "--decode" }, {}) end
	--: is_function(command.decode, {  }, { OfHgCat })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgCat })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgCat })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgCat })
	M.cat = command
end

--: OfHgClone = { is = "hg clone", words = List(String), places = List(Place) }
--: extends(OfHgClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg clone", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgClone })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "clone" }, list)
	 end
	--: is_function(command.call, { List(OfHgClone) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgClone })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgClone })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgClone })
	function command.noupdate() return made({ "--noupdate" }, {}) end
	--: is_function(command.noupdate, {  }, { OfHgClone })
	function command.updaterev(value) return made({ "--updaterev", words.text(value) }, {  }) end
	--: is_function(command.updaterev, { String }, { OfHgClone })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgClone })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfHgClone })
	function command.pull() return made({ "--pull" }, {}) end
	--: is_function(command.pull, {  }, { OfHgClone })
	function command.uncompressed() return made({ "--uncompressed" }, {}) end
	--: is_function(command.uncompressed, {  }, { OfHgClone })
	function command.stream() return made({ "--stream" }, {}) end
	--: is_function(command.stream, {  }, { OfHgClone })
	function command.ssh(value) return made({ "--ssh", words.text(value) }, {  }) end
	--: is_function(command.ssh, { String }, { OfHgClone })
	function command.remotecmd(value) return made({ "--remotecmd", words.text(value) }, {  }) end
	--: is_function(command.remotecmd, { String }, { OfHgClone })
	function command.insecure() return made({ "--insecure" }, {}) end
	--: is_function(command.insecure, {  }, { OfHgClone })
	M.clone = command
end

--: OfHgCommit = { is = "hg commit", words = List(String), places = List(Place) }
--: extends(OfHgCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg commit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgCommit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "commit" }, list)
	 end
	--: is_function(command.call, { List(OfHgCommit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgCommit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgCommit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgCommit })
	function command.addremove() return made({ "--addremove" }, {}) end
	--: is_function(command.addremove, {  }, { OfHgCommit })
	function command.close_branch() return made({ "--close-branch" }, {}) end
	--: is_function(command.close_branch, {  }, { OfHgCommit })
	function command.amend() return made({ "--amend" }, {}) end
	--: is_function(command.amend, {  }, { OfHgCommit })
	function command.secret() return made({ "--secret" }, {}) end
	--: is_function(command.secret, {  }, { OfHgCommit })
	function command.draft() return made({ "--draft" }, {}) end
	--: is_function(command.draft, {  }, { OfHgCommit })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfHgCommit })
	function command.force_close_branch() return made({ "--force-close-branch" }, {}) end
	--: is_function(command.force_close_branch, {  }, { OfHgCommit })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfHgCommit })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgCommit })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgCommit })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfHgCommit })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfHgCommit })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfHgCommit })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfHgCommit })
	function command.subrepos() return made({ "--subrepos" }, {}) end
	--: is_function(command.subrepos, {  }, { OfHgCommit })
	M.commit = command
end

--: OfHgConfig = { is = "hg config", words = List(String), places = List(Place) }
--: extends(OfHgConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg config", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgConfig })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "config" }, list)
	 end
	--: is_function(command.call, { List(OfHgConfig) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgConfig })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgConfig })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgConfig })
	function command.untrusted() return made({ "--untrusted" }, {}) end
	--: is_function(command.untrusted, {  }, { OfHgConfig })
	function command.exp_all_known() return made({ "--exp-all-known" }, {}) end
	--: is_function(command.exp_all_known, {  }, { OfHgConfig })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfHgConfig })
	function command.local_() return made({ "--local" }, {}) end
	--: is_function(command.local_, {  }, { OfHgConfig })
	function command.source() return made({ "--source" }, {}) end
	--: is_function(command.source, {  }, { OfHgConfig })
	function command.shared() return made({ "--shared" }, {}) end
	--: is_function(command.shared, {  }, { OfHgConfig })
	function command.non_shared() return made({ "--non-shared" }, {}) end
	--: is_function(command.non_shared, {  }, { OfHgConfig })
	function command.global() return made({ "--global" }, {}) end
	--: is_function(command.global, {  }, { OfHgConfig })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgConfig })
	M.config = command
end

--: OfHgContinue = { is = "hg continue", words = List(String), places = List(Place) }
--: extends(OfHgContinue, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg continue", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgContinue })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "continue" }, list)
	 end
	--: is_function(command.call, { List(OfHgContinue) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgContinue })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgContinue })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgContinue })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfHgContinue })
	M.continue = command
end

--: OfHgCopy = { is = "hg copy", words = List(String), places = List(Place) }
--: extends(OfHgCopy, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg copy", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgCopy })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "copy" }, list)
	 end
	--: is_function(command.call, { List(OfHgCopy) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgCopy })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgCopy })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgCopy })
	function command.forget(value) return made({ "--forget", words.text(value) }, {  }) end
	--: is_function(command.forget, { String }, { OfHgCopy })
	function command.after() return made({ "--after" }, {}) end
	--: is_function(command.after, {  }, { OfHgCopy })
	function command.at_rev(value) return made({ "--at-rev", words.text(value) }, {  }) end
	--: is_function(command.at_rev, { String }, { OfHgCopy })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgCopy })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgCopy })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgCopy })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfHgCopy })
	M.copy = command
end

--: OfHgDiff = { is = "hg diff", words = List(String), places = List(Place) }
--: extends(OfHgDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "diff" }, list)
	 end
	--: is_function(command.call, { List(OfHgDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgDiff })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgDiff })
	function command.from(value) return made({ "--from", words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfHgDiff })
	function command.to(value) return made({ "--to", words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfHgDiff })
	function command.change(value) return made({ "--change", words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfHgDiff })
	function command.ignore_changes_from_ancestors() return made({ "--ignore-changes-from-ancestors" }, {}) end
	--: is_function(command.ignore_changes_from_ancestors, {  }, { OfHgDiff })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfHgDiff })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfHgDiff })
	function command.binary() return made({ "--binary" }, {}) end
	--: is_function(command.binary, {  }, { OfHgDiff })
	function command.nodates() return made({ "--nodates" }, {}) end
	--: is_function(command.nodates, {  }, { OfHgDiff })
	function command.noprefix() return made({ "--noprefix" }, {}) end
	--: is_function(command.noprefix, {  }, { OfHgDiff })
	function command.show_function() return made({ "--show-function" }, {}) end
	--: is_function(command.show_function, {  }, { OfHgDiff })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfHgDiff })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfHgDiff })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfHgDiff })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfHgDiff })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfHgDiff })
	function command.unified(value) return made({ "--unified", words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfHgDiff })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfHgDiff })
	function command.root(value) return made({ "--root", value.path }, { value }) end
	--: is_function(command.root, { Place }, { OfHgDiff })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgDiff })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgDiff })
	function command.subrepos() return made({ "--subrepos" }, {}) end
	--: is_function(command.subrepos, {  }, { OfHgDiff })
	M.diff = command
end

--: OfHgExport = { is = "hg export", words = List(String), places = List(Place) }
--: extends(OfHgExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg export", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgExport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "export" }, list)
	 end
	--: is_function(command.call, { List(OfHgExport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgExport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgExport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgExport })
	function command.bookmark(value) return made({ "--bookmark", words.text(value) }, {  }) end
	--: is_function(command.bookmark, { String }, { OfHgExport })
	function command.output(value) return made({ "--output", words.text(value) }, {  }) end
	--: is_function(command.output, { String }, { OfHgExport })
	function command.switch_parent() return made({ "--switch-parent" }, {}) end
	--: is_function(command.switch_parent, {  }, { OfHgExport })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgExport })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfHgExport })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfHgExport })
	function command.binary() return made({ "--binary" }, {}) end
	--: is_function(command.binary, {  }, { OfHgExport })
	function command.nodates() return made({ "--nodates" }, {}) end
	--: is_function(command.nodates, {  }, { OfHgExport })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgExport })
	M.export = command
end

--: OfHgFiles = { is = "hg files", words = List(String), places = List(Place) }
--: extends(OfHgFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg files", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgFiles })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "files" }, list)
	 end
	--: is_function(command.call, { List(OfHgFiles) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgFiles })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgFiles })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgFiles })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgFiles })
	function command.print0() return made({ "--print0" }, {}) end
	--: is_function(command.print0, {  }, { OfHgFiles })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgFiles })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgFiles })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgFiles })
	function command.subrepos() return made({ "--subrepos" }, {}) end
	--: is_function(command.subrepos, {  }, { OfHgFiles })
	M.files = command
end

--: OfHgForget = { is = "hg forget", words = List(String), places = List(Place) }
--: extends(OfHgForget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg forget", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgForget })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "forget" }, list)
	 end
	--: is_function(command.call, { List(OfHgForget) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgForget })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgForget })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgForget })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfHgForget })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgForget })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgForget })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfHgForget })
	M.forget = command
end

--: OfHgGraft = { is = "hg graft", words = List(String), places = List(Place) }
--: extends(OfHgGraft, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg graft", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgGraft })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "graft" }, list)
	 end
	--: is_function(command.call, { List(OfHgGraft) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgGraft })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgGraft })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgGraft })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgGraft })
	function command.base(value) return made({ "--base", words.text(value) }, {  }) end
	--: is_function(command.base, { String }, { OfHgGraft })
	function command.to(value) return made({ "--to", words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfHgGraft })
	function command.continue() return made({ "--continue" }, {}) end
	--: is_function(command.continue, {  }, { OfHgGraft })
	function command.stop() return made({ "--stop" }, {}) end
	--: is_function(command.stop, {  }, { OfHgGraft })
	function command.abort() return made({ "--abort" }, {}) end
	--: is_function(command.abort, {  }, { OfHgGraft })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfHgGraft })
	function command.log() return made({ "--log" }, {}) end
	--: is_function(command.log, {  }, { OfHgGraft })
	function command.no_commit() return made({ "--no-commit" }, {}) end
	--: is_function(command.no_commit, {  }, { OfHgGraft })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgGraft })
	function command.currentdate() return made({ "--currentdate" }, {}) end
	--: is_function(command.currentdate, {  }, { OfHgGraft })
	function command.currentuser() return made({ "--currentuser" }, {}) end
	--: is_function(command.currentuser, {  }, { OfHgGraft })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfHgGraft })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfHgGraft })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfHgGraft })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfHgGraft })
	M.graft = command
end

--: OfHgGrep = { is = "hg grep", words = List(String), places = List(Place) }
--: extends(OfHgGrep, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg grep", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgGrep })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "grep" }, list)
	 end
	--: is_function(command.call, { List(OfHgGrep) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgGrep })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgGrep })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgGrep })
	function command.print0() return made({ "--print0" }, {}) end
	--: is_function(command.print0, {  }, { OfHgGrep })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfHgGrep })
	function command.diff() return made({ "--diff" }, {}) end
	--: is_function(command.diff, {  }, { OfHgGrep })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfHgGrep })
	function command.follow() return made({ "--follow" }, {}) end
	--: is_function(command.follow, {  }, { OfHgGrep })
	function command.ignore_case() return made({ "--ignore-case" }, {}) end
	--: is_function(command.ignore_case, {  }, { OfHgGrep })
	function command.files_with_matches() return made({ "--files-with-matches" }, {}) end
	--: is_function(command.files_with_matches, {  }, { OfHgGrep })
	function command.line_number() return made({ "--line-number" }, {}) end
	--: is_function(command.line_number, {  }, { OfHgGrep })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgGrep })
	function command.all_files() return made({ "--all-files" }, {}) end
	--: is_function(command.all_files, {  }, { OfHgGrep })
	function command.user() return made({ "--user" }, {}) end
	--: is_function(command.user, {  }, { OfHgGrep })
	function command.date() return made({ "--date" }, {}) end
	--: is_function(command.date, {  }, { OfHgGrep })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgGrep })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgGrep })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgGrep })
	M.grep = command
end

--: OfHgHeads = { is = "hg heads", words = List(String), places = List(Place) }
--: extends(OfHgHeads, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg heads", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgHeads })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "heads" }, list)
	 end
	--: is_function(command.call, { List(OfHgHeads) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgHeads })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgHeads })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgHeads })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgHeads })
	function command.topo() return made({ "--topo" }, {}) end
	--: is_function(command.topo, {  }, { OfHgHeads })
	function command.active() return made({ "--active" }, {}) end
	--: is_function(command.active, {  }, { OfHgHeads })
	function command.closed() return made({ "--closed" }, {}) end
	--: is_function(command.closed, {  }, { OfHgHeads })
	function command.style(value) return made({ "--style", words.text(value) }, {  }) end
	--: is_function(command.style, { String }, { OfHgHeads })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgHeads })
	M.heads = command
end

--: OfHgHelp = { is = "hg help", words = List(String), places = List(Place) }
--: extends(OfHgHelp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg help", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgHelp })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "help" }, list)
	 end
	--: is_function(command.call, { List(OfHgHelp) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgHelp })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgHelp })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgHelp })
	function command.extension() return made({ "--extension" }, {}) end
	--: is_function(command.extension, {  }, { OfHgHelp })
	function command.command() return made({ "--command" }, {}) end
	--: is_function(command.command, {  }, { OfHgHelp })
	function command.keyword() return made({ "--keyword" }, {}) end
	--: is_function(command.keyword, {  }, { OfHgHelp })
	function command.system(value) return made({ "--system", words.text(value) }, {  }) end
	--: is_function(command.system, { String }, { OfHgHelp })
	M.help = command
end

--: OfHgIdentify = { is = "hg identify", words = List(String), places = List(Place) }
--: extends(OfHgIdentify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg identify", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgIdentify })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "identify" }, list)
	 end
	--: is_function(command.call, { List(OfHgIdentify) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgIdentify })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgIdentify })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgIdentify })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgIdentify })
	function command.num() return made({ "--num" }, {}) end
	--: is_function(command.num, {  }, { OfHgIdentify })
	function command.id() return made({ "--id" }, {}) end
	--: is_function(command.id, {  }, { OfHgIdentify })
	function command.branch() return made({ "--branch" }, {}) end
	--: is_function(command.branch, {  }, { OfHgIdentify })
	function command.tags() return made({ "--tags" }, {}) end
	--: is_function(command.tags, {  }, { OfHgIdentify })
	function command.bookmarks() return made({ "--bookmarks" }, {}) end
	--: is_function(command.bookmarks, {  }, { OfHgIdentify })
	function command.ssh(value) return made({ "--ssh", words.text(value) }, {  }) end
	--: is_function(command.ssh, { String }, { OfHgIdentify })
	function command.remotecmd(value) return made({ "--remotecmd", words.text(value) }, {  }) end
	--: is_function(command.remotecmd, { String }, { OfHgIdentify })
	function command.insecure() return made({ "--insecure" }, {}) end
	--: is_function(command.insecure, {  }, { OfHgIdentify })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgIdentify })
	M.identify = command
end

--: OfHgImport = { is = "hg import", words = List(String), places = List(Place) }
--: extends(OfHgImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg import", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgImport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "import" }, list)
	 end
	--: is_function(command.call, { List(OfHgImport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgImport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgImport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgImport })
	function command.strip(value) return made({ "--strip", words.number(value) }, {  }) end
	--: is_function(command.strip, { Number }, { OfHgImport })
	function command.base(value) return made({ "--base", value.path }, { value }) end
	--: is_function(command.base, { Place }, { OfHgImport })
	function command.secret() return made({ "--secret" }, {}) end
	--: is_function(command.secret, {  }, { OfHgImport })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfHgImport })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgImport })
	function command.no_commit() return made({ "--no-commit" }, {}) end
	--: is_function(command.no_commit, {  }, { OfHgImport })
	function command.bypass() return made({ "--bypass" }, {}) end
	--: is_function(command.bypass, {  }, { OfHgImport })
	function command.partial() return made({ "--partial" }, {}) end
	--: is_function(command.partial, {  }, { OfHgImport })
	function command.exact() return made({ "--exact" }, {}) end
	--: is_function(command.exact, {  }, { OfHgImport })
	function command.prefix(value) return made({ "--prefix", value.path }, { value }) end
	--: is_function(command.prefix, { Place }, { OfHgImport })
	function command.import_branch() return made({ "--import-branch" }, {}) end
	--: is_function(command.import_branch, {  }, { OfHgImport })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfHgImport })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfHgImport })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfHgImport })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfHgImport })
	function command.similarity(value) return made({ "--similarity", words.text(value) }, {  }) end
	--: is_function(command.similarity, { String }, { OfHgImport })
	M.import = command
end

--: OfHgIncoming = { is = "hg incoming", words = List(String), places = List(Place) }
--: extends(OfHgIncoming, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg incoming", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgIncoming })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "incoming" }, list)
	 end
	--: is_function(command.call, { List(OfHgIncoming) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgIncoming })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgIncoming })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgIncoming })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgIncoming })
	function command.newest_first() return made({ "--newest-first" }, {}) end
	--: is_function(command.newest_first, {  }, { OfHgIncoming })
	function command.bundle(value) return made({ "--bundle", value.path }, { value }) end
	--: is_function(command.bundle, { Place }, { OfHgIncoming })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgIncoming })
	function command.bookmarks() return made({ "--bookmarks" }, {}) end
	--: is_function(command.bookmarks, {  }, { OfHgIncoming })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfHgIncoming })
	function command.remote_hidden() return made({ "--remote-hidden" }, {}) end
	--: is_function(command.remote_hidden, {  }, { OfHgIncoming })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfHgIncoming })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfHgIncoming })
	function command.limit(value) return made({ "--limit", words.number(value) }, {  }) end
	--: is_function(command.limit, { Number }, { OfHgIncoming })
	function command.no_merges() return made({ "--no-merges" }, {}) end
	--: is_function(command.no_merges, {  }, { OfHgIncoming })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfHgIncoming })
	function command.graph() return made({ "--graph" }, {}) end
	--: is_function(command.graph, {  }, { OfHgIncoming })
	function command.style(value) return made({ "--style", words.text(value) }, {  }) end
	--: is_function(command.style, { String }, { OfHgIncoming })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgIncoming })
	function command.ssh(value) return made({ "--ssh", words.text(value) }, {  }) end
	--: is_function(command.ssh, { String }, { OfHgIncoming })
	function command.remotecmd(value) return made({ "--remotecmd", words.text(value) }, {  }) end
	--: is_function(command.remotecmd, { String }, { OfHgIncoming })
	function command.insecure() return made({ "--insecure" }, {}) end
	--: is_function(command.insecure, {  }, { OfHgIncoming })
	function command.subrepos() return made({ "--subrepos" }, {}) end
	--: is_function(command.subrepos, {  }, { OfHgIncoming })
	M.incoming = command
end

--: OfHgInit = { is = "hg init", words = List(String), places = List(Place) }
--: extends(OfHgInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg init", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgInit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "init" }, list)
	 end
	--: is_function(command.call, { List(OfHgInit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgInit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgInit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgInit })
	function command.ssh(value) return made({ "--ssh", words.text(value) }, {  }) end
	--: is_function(command.ssh, { String }, { OfHgInit })
	function command.remotecmd(value) return made({ "--remotecmd", words.text(value) }, {  }) end
	--: is_function(command.remotecmd, { String }, { OfHgInit })
	function command.insecure() return made({ "--insecure" }, {}) end
	--: is_function(command.insecure, {  }, { OfHgInit })
	M.init = command
end

--: OfHgLocate = { is = "hg locate", words = List(String), places = List(Place) }
--: extends(OfHgLocate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg locate", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgLocate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "locate" }, list)
	 end
	--: is_function(command.call, { List(OfHgLocate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgLocate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgLocate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgLocate })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgLocate })
	function command.print0() return made({ "--print0" }, {}) end
	--: is_function(command.print0, {  }, { OfHgLocate })
	function command.fullpath() return made({ "--fullpath" }, {}) end
	--: is_function(command.fullpath, {  }, { OfHgLocate })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgLocate })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgLocate })
	M.locate = command
end

--: OfHgLog = { is = "hg log", words = List(String), places = List(Place) }
--: extends(OfHgLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg log", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgLog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "log" }, list)
	 end
	--: is_function(command.call, { List(OfHgLog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgLog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgLog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgLog })
	function command.follow() return made({ "--follow" }, {}) end
	--: is_function(command.follow, {  }, { OfHgLog })
	function command.follow_first() return made({ "--follow-first" }, {}) end
	--: is_function(command.follow_first, {  }, { OfHgLog })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfHgLog })
	function command.copies() return made({ "--copies" }, {}) end
	--: is_function(command.copies, {  }, { OfHgLog })
	function command.keyword(value) return made({ "--keyword", words.text(value) }, {  }) end
	--: is_function(command.keyword, { String }, { OfHgLog })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgLog })
	function command.line_range(value) return made({ "--line-range", words.text(value) }, {  }) end
	--: is_function(command.line_range, { String }, { OfHgLog })
	function command.removed() return made({ "--removed" }, {}) end
	--: is_function(command.removed, {  }, { OfHgLog })
	function command.only_merges() return made({ "--only-merges" }, {}) end
	--: is_function(command.only_merges, {  }, { OfHgLog })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfHgLog })
	function command.only_branch(value) return made({ "--only-branch", words.text(value) }, {  }) end
	--: is_function(command.only_branch, { String }, { OfHgLog })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfHgLog })
	function command.bookmark(value) return made({ "--bookmark", words.text(value) }, {  }) end
	--: is_function(command.bookmark, { String }, { OfHgLog })
	function command.prune(value) return made({ "--prune", words.text(value) }, {  }) end
	--: is_function(command.prune, { String }, { OfHgLog })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfHgLog })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfHgLog })
	function command.limit(value) return made({ "--limit", words.number(value) }, {  }) end
	--: is_function(command.limit, { Number }, { OfHgLog })
	function command.no_merges() return made({ "--no-merges" }, {}) end
	--: is_function(command.no_merges, {  }, { OfHgLog })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfHgLog })
	function command.graph() return made({ "--graph" }, {}) end
	--: is_function(command.graph, {  }, { OfHgLog })
	function command.style(value) return made({ "--style", words.text(value) }, {  }) end
	--: is_function(command.style, { String }, { OfHgLog })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgLog })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgLog })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgLog })
	M.log = command
end

--: OfHgManifest = { is = "hg manifest", words = List(String), places = List(Place) }
--: extends(OfHgManifest, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg manifest", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgManifest })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "manifest" }, list)
	 end
	--: is_function(command.call, { List(OfHgManifest) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgManifest })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgManifest })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgManifest })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgManifest })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfHgManifest })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgManifest })
	M.manifest = command
end

--: OfHgMerge = { is = "hg merge", words = List(String), places = List(Place) }
--: extends(OfHgMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg merge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgMerge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "merge" }, list)
	 end
	--: is_function(command.call, { List(OfHgMerge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgMerge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgMerge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgMerge })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgMerge })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgMerge })
	function command.preview() return made({ "--preview" }, {}) end
	--: is_function(command.preview, {  }, { OfHgMerge })
	function command.abort() return made({ "--abort" }, {}) end
	--: is_function(command.abort, {  }, { OfHgMerge })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfHgMerge })
	M.merge = command
end

--: OfHgNone = { is = "hg none", words = List(String), places = List(Place) }
--: extends(OfHgNone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg none", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgNone })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "none" }, list)
	 end
	--: is_function(command.call, { List(OfHgNone) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgNone })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgNone })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgNone })
	M.none = command
end

--: OfHgOutgoing = { is = "hg outgoing", words = List(String), places = List(Place) }
--: extends(OfHgOutgoing, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg outgoing", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgOutgoing })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "outgoing" }, list)
	 end
	--: is_function(command.call, { List(OfHgOutgoing) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgOutgoing })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgOutgoing })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgOutgoing })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgOutgoing })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgOutgoing })
	function command.newest_first() return made({ "--newest-first" }, {}) end
	--: is_function(command.newest_first, {  }, { OfHgOutgoing })
	function command.bookmarks() return made({ "--bookmarks" }, {}) end
	--: is_function(command.bookmarks, {  }, { OfHgOutgoing })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfHgOutgoing })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfHgOutgoing })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfHgOutgoing })
	function command.limit(value) return made({ "--limit", words.number(value) }, {  }) end
	--: is_function(command.limit, { Number }, { OfHgOutgoing })
	function command.no_merges() return made({ "--no-merges" }, {}) end
	--: is_function(command.no_merges, {  }, { OfHgOutgoing })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfHgOutgoing })
	function command.graph() return made({ "--graph" }, {}) end
	--: is_function(command.graph, {  }, { OfHgOutgoing })
	function command.style(value) return made({ "--style", words.text(value) }, {  }) end
	--: is_function(command.style, { String }, { OfHgOutgoing })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgOutgoing })
	function command.ssh(value) return made({ "--ssh", words.text(value) }, {  }) end
	--: is_function(command.ssh, { String }, { OfHgOutgoing })
	function command.remotecmd(value) return made({ "--remotecmd", words.text(value) }, {  }) end
	--: is_function(command.remotecmd, { String }, { OfHgOutgoing })
	function command.insecure() return made({ "--insecure" }, {}) end
	--: is_function(command.insecure, {  }, { OfHgOutgoing })
	function command.subrepos() return made({ "--subrepos" }, {}) end
	--: is_function(command.subrepos, {  }, { OfHgOutgoing })
	M.outgoing = command
end

--: OfHgParents = { is = "hg parents", words = List(String), places = List(Place) }
--: extends(OfHgParents, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg parents", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgParents })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "parents" }, list)
	 end
	--: is_function(command.call, { List(OfHgParents) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgParents })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgParents })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgParents })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgParents })
	function command.style(value) return made({ "--style", words.text(value) }, {  }) end
	--: is_function(command.style, { String }, { OfHgParents })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgParents })
	M.parents = command
end

--: OfHgPaths = { is = "hg paths", words = List(String), places = List(Place) }
--: extends(OfHgPaths, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg paths", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgPaths })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "paths" }, list)
	 end
	--: is_function(command.call, { List(OfHgPaths) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgPaths })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgPaths })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgPaths })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgPaths })
	M.paths = command
end

--: OfHgPhase = { is = "hg phase", words = List(String), places = List(Place) }
--: extends(OfHgPhase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg phase", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgPhase })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "phase" }, list)
	 end
	--: is_function(command.call, { List(OfHgPhase) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgPhase })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgPhase })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgPhase })
	function command.public() return made({ "--public" }, {}) end
	--: is_function(command.public, {  }, { OfHgPhase })
	function command.draft() return made({ "--draft" }, {}) end
	--: is_function(command.draft, {  }, { OfHgPhase })
	function command.secret() return made({ "--secret" }, {}) end
	--: is_function(command.secret, {  }, { OfHgPhase })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgPhase })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgPhase })
	M.phase = command
end

--: OfHgPull = { is = "hg pull", words = List(String), places = List(Place) }
--: extends(OfHgPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg pull", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgPull })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "pull" }, list)
	 end
	--: is_function(command.call, { List(OfHgPull) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgPull })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgPull })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgPull })
	function command.update() return made({ "--update" }, {}) end
	--: is_function(command.update, {  }, { OfHgPull })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgPull })
	function command.confirm() return made({ "--confirm" }, {}) end
	--: is_function(command.confirm, {  }, { OfHgPull })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgPull })
	function command.bookmark(value) return made({ "--bookmark", words.text(value) }, {  }) end
	--: is_function(command.bookmark, { String }, { OfHgPull })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfHgPull })
	function command.remote_hidden() return made({ "--remote-hidden" }, {}) end
	--: is_function(command.remote_hidden, {  }, { OfHgPull })
	function command.ssh(value) return made({ "--ssh", words.text(value) }, {  }) end
	--: is_function(command.ssh, { String }, { OfHgPull })
	function command.remotecmd(value) return made({ "--remotecmd", words.text(value) }, {  }) end
	--: is_function(command.remotecmd, { String }, { OfHgPull })
	function command.insecure() return made({ "--insecure" }, {}) end
	--: is_function(command.insecure, {  }, { OfHgPull })
	M.pull = command
end

--: OfHgPurge = { is = "hg purge", words = List(String), places = List(Place) }
--: extends(OfHgPurge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg purge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgPurge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "purge" }, list)
	 end
	--: is_function(command.call, { List(OfHgPurge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgPurge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgPurge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgPurge })
	function command.abort_on_err() return made({ "--abort-on-err" }, {}) end
	--: is_function(command.abort_on_err, {  }, { OfHgPurge })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfHgPurge })
	function command.ignored() return made({ "--ignored" }, {}) end
	--: is_function(command.ignored, {  }, { OfHgPurge })
	function command.dirs() return made({ "--dirs" }, {}) end
	--: is_function(command.dirs, {  }, { OfHgPurge })
	function command.files() return made({ "--files" }, {}) end
	--: is_function(command.files, {  }, { OfHgPurge })
	function command.print() return made({ "--print" }, {}) end
	--: is_function(command.print, {  }, { OfHgPurge })
	function command.print0() return made({ "--print0" }, {}) end
	--: is_function(command.print0, {  }, { OfHgPurge })
	function command.confirm() return made({ "--confirm" }, {}) end
	--: is_function(command.confirm, {  }, { OfHgPurge })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgPurge })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgPurge })
	M.purge = command
end

--: OfHgPush = { is = "hg push", words = List(String), places = List(Place) }
--: extends(OfHgPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg push", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgPush })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "push" }, list)
	 end
	--: is_function(command.call, { List(OfHgPush) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgPush })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgPush })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgPush })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgPush })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgPush })
	function command.bookmark(value) return made({ "--bookmark", words.text(value) }, {  }) end
	--: is_function(command.bookmark, { String }, { OfHgPush })
	function command.all_bookmarks() return made({ "--all-bookmarks" }, {}) end
	--: is_function(command.all_bookmarks, {  }, { OfHgPush })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfHgPush })
	function command.new_branch() return made({ "--new-branch" }, {}) end
	--: is_function(command.new_branch, {  }, { OfHgPush })
	function command.pushvars(value) return made({ "--pushvars", words.text(value) }, {  }) end
	--: is_function(command.pushvars, { String }, { OfHgPush })
	function command.publish() return made({ "--publish" }, {}) end
	--: is_function(command.publish, {  }, { OfHgPush })
	function command.ssh(value) return made({ "--ssh", words.text(value) }, {  }) end
	--: is_function(command.ssh, { String }, { OfHgPush })
	function command.remotecmd(value) return made({ "--remotecmd", words.text(value) }, {  }) end
	--: is_function(command.remotecmd, { String }, { OfHgPush })
	function command.insecure() return made({ "--insecure" }, {}) end
	--: is_function(command.insecure, {  }, { OfHgPush })
	M.push = command
end

--: OfHgRecover = { is = "hg recover", words = List(String), places = List(Place) }
--: extends(OfHgRecover, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg recover", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgRecover })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "recover" }, list)
	 end
	--: is_function(command.call, { List(OfHgRecover) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgRecover })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgRecover })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgRecover })
	function command.verify() return made({ "--verify" }, {}) end
	--: is_function(command.verify, {  }, { OfHgRecover })
	M.recover = command
end

--: OfHgRemove = { is = "hg remove", words = List(String), places = List(Place) }
--: extends(OfHgRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg remove", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgRemove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "remove" }, list)
	 end
	--: is_function(command.call, { List(OfHgRemove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgRemove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgRemove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgRemove })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgRemove })
	function command.after() return made({ "--after" }, {}) end
	--: is_function(command.after, {  }, { OfHgRemove })
	function command.Af() return made({ "-Af" }, {}) end
	--: is_function(command.Af, {  }, { OfHgRemove })
	function command.subrepos() return made({ "--subrepos" }, {}) end
	--: is_function(command.subrepos, {  }, { OfHgRemove })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgRemove })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgRemove })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfHgRemove })
	M.remove = command
end

--: OfHgRename = { is = "hg rename", words = List(String), places = List(Place) }
--: extends(OfHgRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg rename", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgRename })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "rename" }, list)
	 end
	--: is_function(command.call, { List(OfHgRename) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgRename })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgRename })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgRename })
	function command.forget() return made({ "--forget" }, {}) end
	--: is_function(command.forget, {  }, { OfHgRename })
	function command.after() return made({ "--after" }, {}) end
	--: is_function(command.after, {  }, { OfHgRename })
	function command.at_rev(value) return made({ "--at-rev", words.text(value) }, {  }) end
	--: is_function(command.at_rev, { String }, { OfHgRename })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgRename })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgRename })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgRename })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfHgRename })
	M.rename = command
end

--: OfHgResolve = { is = "hg resolve", words = List(String), places = List(Place) }
--: extends(OfHgResolve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg resolve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgResolve })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "resolve" }, list)
	 end
	--: is_function(command.call, { List(OfHgResolve) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgResolve })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgResolve })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgResolve })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfHgResolve })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfHgResolve })
	function command.mark() return made({ "--mark" }, {}) end
	--: is_function(command.mark, {  }, { OfHgResolve })
	function command.unmark() return made({ "--unmark" }, {}) end
	--: is_function(command.unmark, {  }, { OfHgResolve })
	function command.no_status() return made({ "--no-status" }, {}) end
	--: is_function(command.no_status, {  }, { OfHgResolve })
	function command.re_merge() return made({ "--re-merge" }, {}) end
	--: is_function(command.re_merge, {  }, { OfHgResolve })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfHgResolve })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgResolve })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgResolve })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgResolve })
	M.resolve = command
end

--: OfHgRevert = { is = "hg revert", words = List(String), places = List(Place) }
--: extends(OfHgRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg revert", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgRevert })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "revert" }, list)
	 end
	--: is_function(command.call, { List(OfHgRevert) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgRevert })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgRevert })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgRevert })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfHgRevert })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfHgRevert })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgRevert })
	function command.no_backup() return made({ "--no-backup" }, {}) end
	--: is_function(command.no_backup, {  }, { OfHgRevert })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfHgRevert })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgRevert })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgRevert })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfHgRevert })
	M.revert = command
end

--: OfHgRollback = { is = "hg rollback", words = List(String), places = List(Place) }
--: extends(OfHgRollback, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg rollback", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgRollback })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "rollback" }, list)
	 end
	--: is_function(command.call, { List(OfHgRollback) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgRollback })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgRollback })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgRollback })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfHgRollback })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgRollback })
	M.rollback = command
end

--: OfHgRoot = { is = "hg root", words = List(String), places = List(Place) }
--: extends(OfHgRoot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg root", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgRoot })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "root" }, list)
	 end
	--: is_function(command.call, { List(OfHgRoot) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgRoot })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgRoot })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgRoot })
	function command.share_source() return made({ "--share-source" }, {}) end
	--: is_function(command.share_source, {  }, { OfHgRoot })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgRoot })
	M.root = command
end

--: OfHgServe = { is = "hg serve", words = List(String), places = List(Place) }
--: extends(OfHgServe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg serve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgServe })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "serve" }, list)
	 end
	--: is_function(command.call, { List(OfHgServe) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgServe })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgServe })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgServe })
	function command.accesslog(value) return made({ "--accesslog", value.path }, { value }) end
	--: is_function(command.accesslog, { Place }, { OfHgServe })
	function command.daemon() return made({ "--daemon" }, {}) end
	--: is_function(command.daemon, {  }, { OfHgServe })
	function command.daemon_postexec(value) return made({ "--daemon-postexec", words.text(value) }, {  }) end
	--: is_function(command.daemon_postexec, { String }, { OfHgServe })
	function command.errorlog(value) return made({ "--errorlog", value.path }, { value }) end
	--: is_function(command.errorlog, { Place }, { OfHgServe })
	function command.port(value) return made({ "--port", words.text(value) }, {  }) end
	--: is_function(command.port, { String }, { OfHgServe })
	function command.address(value) return made({ "--address", words.text(value) }, {  }) end
	--: is_function(command.address, { String }, { OfHgServe })
	function command.prefix(value) return made({ "--prefix", words.text(value) }, {  }) end
	--: is_function(command.prefix, { String }, { OfHgServe })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfHgServe })
	function command.web_conf(value) return made({ "--web-conf", value.path }, { value }) end
	--: is_function(command.web_conf, { Place }, { OfHgServe })
	function command.webdir_conf(value) return made({ "--webdir-conf", value.path }, { value }) end
	--: is_function(command.webdir_conf, { Place }, { OfHgServe })
	function command.pid_file(value) return made({ "--pid-file", value.path }, { value }) end
	--: is_function(command.pid_file, { Place }, { OfHgServe })
	function command.stdio() return made({ "--stdio" }, {}) end
	--: is_function(command.stdio, {  }, { OfHgServe })
	function command.cmdserver(value) return made({ "--cmdserver", words.text(value) }, {  }) end
	--: is_function(command.cmdserver, { String }, { OfHgServe })
	function command.templates(value) return made({ "--templates", words.text(value) }, {  }) end
	--: is_function(command.templates, { String }, { OfHgServe })
	function command.style(value) return made({ "--style", words.text(value) }, {  }) end
	--: is_function(command.style, { String }, { OfHgServe })
	function command.ipv6() return made({ "--ipv6" }, {}) end
	--: is_function(command.ipv6, {  }, { OfHgServe })
	function command.certificate(value) return made({ "--certificate", value.path }, { value }) end
	--: is_function(command.certificate, { Place }, { OfHgServe })
	function command.print_url() return made({ "--print-url" }, {}) end
	--: is_function(command.print_url, {  }, { OfHgServe })
	function command.subrepos() return made({ "--subrepos" }, {}) end
	--: is_function(command.subrepos, {  }, { OfHgServe })
	M.serve = command
end

--: OfHgShelve = { is = "hg shelve", words = List(String), places = List(Place) }
--: extends(OfHgShelve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg shelve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgShelve })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "shelve" }, list)
	 end
	--: is_function(command.call, { List(OfHgShelve) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgShelve })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgShelve })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgShelve })
	function command.addremove() return made({ "--addremove" }, {}) end
	--: is_function(command.addremove, {  }, { OfHgShelve })
	function command.unknown() return made({ "--unknown" }, {}) end
	--: is_function(command.unknown, {  }, { OfHgShelve })
	function command.cleanup() return made({ "--cleanup" }, {}) end
	--: is_function(command.cleanup, {  }, { OfHgShelve })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfHgShelve })
	function command.delete() return made({ "--delete" }, {}) end
	--: is_function(command.delete, {  }, { OfHgShelve })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfHgShelve })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfHgShelve })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfHgShelve })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfHgShelve })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfHgShelve })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfHgShelve })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfHgShelve })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfHgShelve })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgShelve })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgShelve })
	M.shelve = command
end

--: OfHgStatus = { is = "hg status", words = List(String), places = List(Place) }
--: extends(OfHgStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg status", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgStatus })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "status" }, list)
	 end
	--: is_function(command.call, { List(OfHgStatus) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgStatus })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgStatus })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgStatus })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfHgStatus })
	function command.modified() return made({ "--modified" }, {}) end
	--: is_function(command.modified, {  }, { OfHgStatus })
	function command.added() return made({ "--added" }, {}) end
	--: is_function(command.added, {  }, { OfHgStatus })
	function command.removed() return made({ "--removed" }, {}) end
	--: is_function(command.removed, {  }, { OfHgStatus })
	function command.deleted() return made({ "--deleted" }, {}) end
	--: is_function(command.deleted, {  }, { OfHgStatus })
	function command.clean() return made({ "--clean" }, {}) end
	--: is_function(command.clean, {  }, { OfHgStatus })
	function command.unknown() return made({ "--unknown" }, {}) end
	--: is_function(command.unknown, {  }, { OfHgStatus })
	function command.ignored() return made({ "--ignored" }, {}) end
	--: is_function(command.ignored, {  }, { OfHgStatus })
	function command.no_status() return made({ "--no-status" }, {}) end
	--: is_function(command.no_status, {  }, { OfHgStatus })
	function command.terse(value) return made({ "--terse", words.text(value) }, {  }) end
	--: is_function(command.terse, { String }, { OfHgStatus })
	function command.copies() return made({ "--copies" }, {}) end
	--: is_function(command.copies, {  }, { OfHgStatus })
	function command.print0() return made({ "--print0" }, {}) end
	--: is_function(command.print0, {  }, { OfHgStatus })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgStatus })
	function command.change(value) return made({ "--change", words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfHgStatus })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfHgStatus })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfHgStatus })
	function command.subrepos() return made({ "--subrepos" }, {}) end
	--: is_function(command.subrepos, {  }, { OfHgStatus })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgStatus })
	M.status = command
end

--: OfHgSummary = { is = "hg summary", words = List(String), places = List(Place) }
--: extends(OfHgSummary, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg summary", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgSummary })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "summary" }, list)
	 end
	--: is_function(command.call, { List(OfHgSummary) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgSummary })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgSummary })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgSummary })
	function command.remote() return made({ "--remote" }, {}) end
	--: is_function(command.remote, {  }, { OfHgSummary })
	M.summary = command
end

--: OfHgTag = { is = "hg tag", words = List(String), places = List(Place) }
--: extends(OfHgTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg tag", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgTag })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "tag" }, list)
	 end
	--: is_function(command.call, { List(OfHgTag) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgTag })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgTag })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgTag })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfHgTag })
	function command.local_() return made({ "--local" }, {}) end
	--: is_function(command.local_, {  }, { OfHgTag })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgTag })
	function command.remove() return made({ "--remove" }, {}) end
	--: is_function(command.remove, {  }, { OfHgTag })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfHgTag })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfHgTag })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfHgTag })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfHgTag })
	M.tag = command
end

--: OfHgTags = { is = "hg tags", words = List(String), places = List(Place) }
--: extends(OfHgTags, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg tags", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgTags })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "tags" }, list)
	 end
	--: is_function(command.call, { List(OfHgTags) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgTags })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgTags })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgTags })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgTags })
	M.tags = command
end

--: OfHgTip = { is = "hg tip", words = List(String), places = List(Place) }
--: extends(OfHgTip, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg tip", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgTip })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "tip" }, list)
	 end
	--: is_function(command.call, { List(OfHgTip) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgTip })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgTip })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgTip })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfHgTip })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfHgTip })
	function command.style(value) return made({ "--style", words.text(value) }, {  }) end
	--: is_function(command.style, { String }, { OfHgTip })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgTip })
	M.tip = command
end

--: OfHgUnbundle = { is = "hg unbundle", words = List(String), places = List(Place) }
--: extends(OfHgUnbundle, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg unbundle", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgUnbundle })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "unbundle" }, list)
	 end
	--: is_function(command.call, { List(OfHgUnbundle) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgUnbundle })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgUnbundle })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgUnbundle })
	function command.update() return made({ "--update" }, {}) end
	--: is_function(command.update, {  }, { OfHgUnbundle })
	function command.store_fingerprint() return made({ "--store-fingerprint" }, {}) end
	--: is_function(command.store_fingerprint, {  }, { OfHgUnbundle })
	function command.shape_fingerprints() return made({ "--shape-fingerprints" }, {}) end
	--: is_function(command.shape_fingerprints, {  }, { OfHgUnbundle })
	function command.shape_patterns(value) return made({ "--shape-patterns", words.text(value) }, {  }) end
	--: is_function(command.shape_patterns, { String }, { OfHgUnbundle })
	function command.shape_narrow_patterns(value) return made({ "--shape-narrow-patterns", words.text(value) }, {  }) end
	--: is_function(command.shape_narrow_patterns, { String }, { OfHgUnbundle })
	function command.shape_files(value) return made({ "--shape-files", words.text(value) }, {  }) end
	--: is_function(command.shape_files, { String }, { OfHgUnbundle })
	function command.shape_files_hidden(value) return made({ "--shape-files-hidden", words.text(value) }, {  }) end
	--: is_function(command.shape_files_hidden, { String }, { OfHgUnbundle })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgUnbundle })
	function command.check(value) return made({ "--check", words.text(value) }, {  }) end
	--: is_function(command.check, { String }, { OfHgUnbundle })
	function command.option(value) return made({ "--option", words.text(value) }, {  }) end
	--: is_function(command.option, { String }, { OfHgUnbundle })
	M.unbundle = command
end

--: OfHgUnshelve = { is = "hg unshelve", words = List(String), places = List(Place) }
--: extends(OfHgUnshelve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg unshelve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgUnshelve })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "unshelve" }, list)
	 end
	--: is_function(command.call, { List(OfHgUnshelve) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgUnshelve })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgUnshelve })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgUnshelve })
	function command.abort() return made({ "--abort" }, {}) end
	--: is_function(command.abort, {  }, { OfHgUnshelve })
	function command.continue() return made({ "--continue" }, {}) end
	--: is_function(command.continue, {  }, { OfHgUnshelve })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfHgUnshelve })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfHgUnshelve })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfHgUnshelve })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfHgUnshelve })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfHgUnshelve })
	M.unshelve = command
end

--: OfHgUpdate = { is = "hg update", words = List(String), places = List(Place) }
--: extends(OfHgUpdate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg update", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgUpdate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "update" }, list)
	 end
	--: is_function(command.call, { List(OfHgUpdate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgUpdate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgUpdate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgUpdate })
	function command.clean() return made({ "--clean" }, {}) end
	--: is_function(command.clean, {  }, { OfHgUpdate })
	function command.check() return made({ "--check" }, {}) end
	--: is_function(command.check, {  }, { OfHgUpdate })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfHgUpdate })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfHgUpdate })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgUpdate })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfHgUpdate })
	M.update = command
end

--: OfHgVerify = { is = "hg verify", words = List(String), places = List(Place) }
--: extends(OfHgVerify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg verify", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgVerify })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "verify" }, list)
	 end
	--: is_function(command.call, { List(OfHgVerify) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgVerify })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgVerify })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgVerify })
	function command.full() return made({ "--full" }, {}) end
	--: is_function(command.full, {  }, { OfHgVerify })
	M.verify = command
end

--: OfHgVersion = { is = "hg version", words = List(String), places = List(Place) }
--: extends(OfHgVersion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "hg version", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfHgVersion })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("hg", { "version" }, list)
	 end
	--: is_function(command.call, { List(OfHgVersion) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfHgVersion })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfHgVersion })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfHgVersion })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfHgVersion })
	function command.purge_unknown() return made({ "--purge-unknown" }, {}) end
	--: is_function(command.purge_unknown, {  }, { OfHgVersion })
	function command.purge_ignored() return made({ "--purge-ignored" }, {}) end
	--: is_function(command.purge_ignored, {  }, { OfHgVersion })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfHgVersion })
	function command.source(value) return made({ "--source", words.text(value) }, {  }) end
	--: is_function(command.source, { String }, { OfHgVersion })
	function command.dest(value) return made({ "--dest", words.text(value) }, {  }) end
	--: is_function(command.dest, { String }, { OfHgVersion })
	function command.initial_clone_minimal() return made({ "--initial-clone-minimal" }, {}) end
	--: is_function(command.initial_clone_minimal, {  }, { OfHgVersion })
	M.version = command
end

return M
