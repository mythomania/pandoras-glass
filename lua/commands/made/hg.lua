-- Made by lua/commands/from_manuals/write_lua.lua from 60 sources, hg.1 to hg-version.1. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfHg = { is = "hg", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHg, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHg)
		return { is = "hg", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHg))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHg)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.cwd(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--cwd", value.path }, { value })
	end
	function command.noninteractive()
		--: returns(OfHg)
		return made({ "--noninteractive" }, {})
	end
	function command.quiet()
		--: returns(OfHg)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfHg)
		return made({ "--verbose" }, {})
	end
	function command.color(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--color", words.checked_text(value) }, {  })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.config_file(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--config-file", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfHg)
		return made({ "--debug" }, {})
	end
	function command.debugger()
		--: returns(OfHg)
		return made({ "--debugger" }, {})
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--encoding", words.checked_text(value) }, {  })
	end
	function command.encodingmode(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--encodingmode", words.checked_text(value) }, {  })
	end
	function command.traceback()
		--: returns(OfHg)
		return made({ "--traceback" }, {})
	end
	function command.time()
		--: returns(OfHg)
		return made({ "--time" }, {})
	end
	function command.profile()
		--: returns(OfHg)
		return made({ "--profile" }, {})
	end
	function command.version()
		--: returns(OfHg)
		return made({ "--version" }, {})
	end
	function command.help()
		--: returns(OfHg)
		return made({ "--help" }, {})
	end
	function command.hidden()
		--: returns(OfHg)
		return made({ "--hidden" }, {})
	end
	function command.pager(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--pager", words.checked_text(value) }, {  })
	end
	function command.f()
		--: returns(OfHg)
		return made({ "-f" }, {})
	end
	function command.A()
		--: returns(OfHg)
		return made({ "-A" }, {})
	end
	function command.Af()
		--: returns(OfHg)
		return made({ "-Af" }, {})
	end
	function command.after()
		--: returns(OfHg)
		return made({ "--after" }, {})
	end
	function command.force()
		--: returns(OfHg)
		return made({ "--force" }, {})
	end
	function command.subrepos()
		--: returns(OfHg)
		return made({ "--subrepos" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfHg)
		return made({ "--dry-run" }, {})
	end
	function command.plus_strictflags()
		--: returns(OfHg)
		return made({ "+strictflags" }, {})
	end
	function command.flagname(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--flagname=" .. words.checked_text(value) }, {  })
	end
	function command.flagname_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--flagname", words.checked_text(value) }, {  })
	end
	function command.ffoo()
		--: returns(OfHg)
		return made({ "-ffoo" }, {})
	end
	function command.d(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "-d", words.checked_text(value) }, {  })
	end
	function command.k(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "-k", words.checked_text(value) }, {  })
	end
	function command.m()
		--: returns(OfHg)
		return made({ "-m" }, {})
	end
	function command.u(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "-u", words.checked_text(value) }, {  })
	end
	function command.b(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "-b", words.checked_text(value) }, {  })
	end
	function command.P(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "-P", words.checked_text(value) }, {  })
	end
	function command.l(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "-l", words.checked_text(value) }, {  })
	end
	function command.apply_changes()
		--: returns(OfHg)
		return made({ "--apply-changes" }, {})
	end
	function command.print_changes()
		--: returns(OfHg)
		return made({ "--print-changes" }, {})
	end
	function command.interactive()
		--: returns(OfHg)
		return made({ "--interactive" }, {})
	end
	function command.edit_lines()
		--: returns(OfHg)
		return made({ "--edit-lines" }, {})
	end
	function command.style(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--style", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.addremove()
		--: returns(OfHg)
		return made({ "--addremove" }, {})
	end
	function command.edit()
		--: returns(OfHg)
		return made({ "--edit" }, {})
	end
	function command.close_branch()
		--: returns(OfHg)
		return made({ "--close-branch" }, {})
	end
	function command.secret()
		--: returns(OfHg)
		return made({ "--secret" }, {})
	end
	function command.draft()
		--: returns(OfHg)
		return made({ "--draft" }, {})
	end
	function command.note(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--note", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.currentdate()
		--: returns(OfHg)
		return made({ "--currentdate" }, {})
	end
	function command.currentuser()
		--: returns(OfHg)
		return made({ "--currentuser" }, {})
	end
	function command.limit(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--limit", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.check_heads()
		--: returns(OfHg)
		return made({ "--check-heads" }, {})
	end
	function command.tombstone(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--tombstone", words.checked_text(value) }, {  })
	end
	function command.date_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.oldtemplate(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--oldtemplate", words.checked_text(value) }, {  })
	end
	function command.dateformat(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--dateformat", words.checked_text(value) }, {  })
	end
	function command.changesets()
		--: returns(OfHg)
		return made({ "--changesets" }, {})
	end
	function command.sort()
		--: returns(OfHg)
		return made({ "--sort" }, {})
	end
	function command.diffstat()
		--: returns(OfHg)
		return made({ "--diffstat" }, {})
	end
	function command.aliases(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--aliases", value.path }, { value })
	end
	function command.background()
		--: returns(OfHg)
		return made({ "--background" }, {})
	end
	function command.message_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile_(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date__(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.branchsort()
		--: returns(OfHg)
		return made({ "--branchsort" }, {})
	end
	function command.datesort()
		--: returns(OfHg)
		return made({ "--datesort" }, {})
	end
	function command.sourcesort()
		--: returns(OfHg)
		return made({ "--sourcesort" }, {})
	end
	function command.closesort()
		--: returns(OfHg)
		return made({ "--closesort" }, {})
	end
	function command.authors(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--authors", value.path }, { value })
	end
	function command.source_type(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--source-type", words.checked_text(value) }, {  })
	end
	function command.dest_type(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--dest-type", words.checked_text(value) }, {  })
	end
	function command.authormap(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--authormap", value.path }, { value })
	end
	function command.filemap(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--filemap", value.path }, { value })
	end
	function command.full()
		--: returns(OfHg)
		return made({ "--full" }, {})
	end
	function command.splicemap(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--splicemap", value.path }, { value })
	end
	function command.branchmap(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--branchmap", value.path }, { value })
	end
	function command.program(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--program", words.checked_text(value) }, {  })
	end
	function command.option(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--option", words.checked_text(value) }, {  })
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--from", words.checked_text(value) }, {  })
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--to", words.checked_text(value) }, {  })
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--change", words.checked_text(value) }, {  })
	end
	function command.per_file()
		--: returns(OfHg)
		return made({ "--per-file" }, {})
	end
	function command.confirm()
		--: returns(OfHg)
		return made({ "--confirm" }, {})
	end
	function command.patch()
		--: returns(OfHg)
		return made({ "--patch" }, {})
	end
	function command.import_marks(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--import-marks", value.path }, { value })
	end
	function command.export_marks(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--export-marks", value.path }, { value })
	end
	function command.authormap_(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--authormap", value.path }, { value })
	end
	function command.force_editor()
		--: returns(OfHg)
		return made({ "--force-editor" }, {})
	end
	function command.switch_parent()
		--: returns(OfHg)
		return made({ "--switch-parent" }, {})
	end
	function command.message__(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile__(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date___(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user__(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.ssh(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--ssh", words.checked_text(value) }, {  })
	end
	function command.remotecmd(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--remotecmd", words.checked_text(value) }, {  })
	end
	function command.insecure()
		--: returns(OfHg)
		return made({ "--insecure" }, {})
	end
	function command.all()
		--: returns(OfHg)
		return made({ "--all" }, {})
	end
	function command.base(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--base", words.checked_text(value) }, {  })
	end
	function command.source(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--source", words.checked_text(value) }, {  })
	end
	function command.working_dir()
		--: returns(OfHg)
		return made({ "--working-dir" }, {})
	end
	function command.whole()
		--: returns(OfHg)
		return made({ "--whole" }, {})
	end
	function command.local_()
		--: returns(OfHg)
		return made({ "--local" }, {})
	end
	function command.force_()
		--: returns(OfHg)
		return made({ "--force" }, {})
	end
	function command.no_commit()
		--: returns(OfHg)
		return made({ "--no-commit" }, {})
	end
	function command.key(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--key", words.checked_text(value) }, {  })
	end
	function command.message___(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.edit_()
		--: returns(OfHg)
		return made({ "--edit" }, {})
	end
	function command.date____(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user___(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.follow()
		--: returns(OfHg)
		return made({ "--follow" }, {})
	end
	function command.follow_first()
		--: returns(OfHg)
		return made({ "--follow-first" }, {})
	end
	function command.date_____(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.copies()
		--: returns(OfHg)
		return made({ "--copies" }, {})
	end
	function command.keyword(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--keyword", words.checked_text(value) }, {  })
	end
	function command.removed()
		--: returns(OfHg)
		return made({ "--removed" }, {})
	end
	function command.only_merges()
		--: returns(OfHg)
		return made({ "--only-merges" }, {})
	end
	function command.user____(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.only_branch(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--only-branch", words.checked_text(value) }, {  })
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.prune(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--prune", words.checked_text(value) }, {  })
	end
	function command.patch_()
		--: returns(OfHg)
		return made({ "--patch" }, {})
	end
	function command.git()
		--: returns(OfHg)
		return made({ "--git" }, {})
	end
	function command.limit_(value)
		--: is(value, Number)
		--: returns(OfHg)
		return made({ "--limit", words.text_from_number(value) }, {  })
	end
	function command.no_merges()
		--: returns(OfHg)
		return made({ "--no-merges" }, {})
	end
	function command.stat()
		--: returns(OfHg)
		return made({ "--stat" }, {})
	end
	function command.graph()
		--: returns(OfHg)
		return made({ "--graph" }, {})
	end
	function command.limit__(value)
		--: is(value, Number)
		--: returns(OfHg)
		return made({ "--limit", words.text_from_number(value) }, {  })
	end
	function command.commands(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--commands", value.path }, { value })
	end
	function command.continue()
		--: returns(OfHg)
		return made({ "--continue" }, {})
	end
	function command.edit_plan()
		--: returns(OfHg)
		return made({ "--edit-plan" }, {})
	end
	function command.keep()
		--: returns(OfHg)
		return made({ "--keep" }, {})
	end
	function command.abort()
		--: returns(OfHg)
		return made({ "--abort" }, {})
	end
	function command.outgoing()
		--: returns(OfHg)
		return made({ "--outgoing" }, {})
	end
	function command.force__()
		--: returns(OfHg)
		return made({ "--force" }, {})
	end
	function command.commits()
		--: returns(OfHg)
		return made({ "--commits" }, {})
	end
	function command.patch__()
		--: returns(OfHg)
		return made({ "--patch" }, {})
	end
	function command.limit___(value)
		--: is(value, Number)
		--: returns(OfHg)
		return made({ "--limit", words.text_from_number(value) }, {  })
	end
	function command.default()
		--: returns(OfHg)
		return made({ "--default" }, {})
	end
	function command.rcfile(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--rcfile", value.path }, { value })
	end
	function command.all_()
		--: returns(OfHg)
		return made({ "--all" }, {})
	end
	function command.ignore()
		--: returns(OfHg)
		return made({ "--ignore" }, {})
	end
	function command.unknown()
		--: returns(OfHg)
		return made({ "--unknown" }, {})
	end
	function command.size(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--size", words.checked_text(value) }, {  })
	end
	function command.to_normal()
		--: returns(OfHg)
		return made({ "--to-normal" }, {})
	end
	function command.ssh_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--ssh", words.checked_text(value) }, {  })
	end
	function command.pull()
		--: returns(OfHg)
		return made({ "--pull" }, {})
	end
	function command.noupdate()
		--: returns(OfHg)
		return made({ "--noupdate" }, {})
	end
	function command.uncompressed()
		--: returns(OfHg)
		return made({ "--uncompressed" }, {})
	end
	function command.patches(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--patches", words.checked_text(value) }, {  })
	end
	function command.ssh__(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--ssh", words.checked_text(value) }, {  })
	end
	function command.create_repo()
		--: returns(OfHg)
		return made({ "--create-repo" }, {})
	end
	function command.addremove_()
		--: returns(OfHg)
		return made({ "--addremove" }, {})
	end
	function command.amend()
		--: returns(OfHg)
		return made({ "--amend" }, {})
	end
	function command.edit__()
		--: returns(OfHg)
		return made({ "--edit" }, {})
	end
	function command.force_close_branch()
		--: returns(OfHg)
		return made({ "--force-close-branch" }, {})
	end
	function command.message____(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile___(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date______(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user_____(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.edit___()
		--: returns(OfHg)
		return made({ "--edit" }, {})
	end
	function command.force___()
		--: returns(OfHg)
		return made({ "--force" }, {})
	end
	function command.user______(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.date_______(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.message_____(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile____(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--logfile", value.path }, { value })
	end
	function command.edit____()
		--: returns(OfHg)
		return made({ "--edit" }, {})
	end
	function command.short()
		--: returns(OfHg)
		return made({ "--short" }, {})
	end
	function command.user_______(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.date________(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.message______(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile_____(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--logfile", value.path }, { value })
	end
	function command.edit_____()
		--: returns(OfHg)
		return made({ "--edit" }, {})
	end
	function command.keep_()
		--: returns(OfHg)
		return made({ "--keep" }, {})
	end
	function command.message_______(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile______(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--logfile", value.path }, { value })
	end
	function command.last()
		--: returns(OfHg)
		return made({ "--last" }, {})
	end
	function command.summary()
		--: returns(OfHg)
		return made({ "--summary" }, {})
	end
	function command.keep__()
		--: returns(OfHg)
		return made({ "--keep" }, {})
	end
	function command.applied()
		--: returns(OfHg)
		return made({ "--applied" }, {})
	end
	function command.keep_changes()
		--: returns(OfHg)
		return made({ "--keep-changes" }, {})
	end
	function command.force____()
		--: returns(OfHg)
		return made({ "--force" }, {})
	end
	function command.no_backup()
		--: returns(OfHg)
		return made({ "--no-backup" }, {})
	end
	function command.list()
		--: returns(OfHg)
		return made({ "--list" }, {})
	end
	function command.none()
		--: returns(OfHg)
		return made({ "--none" }, {})
	end
	function command.summary_()
		--: returns(OfHg)
		return made({ "--summary" }, {})
	end
	function command.all__()
		--: returns(OfHg)
		return made({ "--all" }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.force_____()
		--: returns(OfHg)
		return made({ "--force" }, {})
	end
	function command.summary__()
		--: returns(OfHg)
		return made({ "--summary" }, {})
	end
	function command.force______()
		--: returns(OfHg)
		return made({ "--force" }, {})
	end
	function command.exact()
		--: returns(OfHg)
		return made({ "--exact" }, {})
	end
	function command.list_()
		--: returns(OfHg)
		return made({ "--list" }, {})
	end
	function command.all___()
		--: returns(OfHg)
		return made({ "--all" }, {})
	end
	function command.merge()
		--: returns(OfHg)
		return made({ "--merge" }, {})
	end
	function command.name_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.move()
		--: returns(OfHg)
		return made({ "--move" }, {})
	end
	function command.list__()
		--: returns(OfHg)
		return made({ "--list" }, {})
	end
	function command.active()
		--: returns(OfHg)
		return made({ "--active" }, {})
	end
	function command.create()
		--: returns(OfHg)
		return made({ "--create" }, {})
	end
	function command.rename()
		--: returns(OfHg)
		return made({ "--rename" }, {})
	end
	function command.delete()
		--: returns(OfHg)
		return made({ "--delete" }, {})
	end
	function command.purge()
		--: returns(OfHg)
		return made({ "--purge" }, {})
	end
	function command.delete_()
		--: returns(OfHg)
		return made({ "--delete" }, {})
	end
	function command.update()
		--: returns(OfHg)
		return made({ "--update" }, {})
	end
	function command.copy()
		--: returns(OfHg)
		return made({ "--copy" }, {})
	end
	function command.name__(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.empty()
		--: returns(OfHg)
		return made({ "--empty" }, {})
	end
	function command.force_______()
		--: returns(OfHg)
		return made({ "--force" }, {})
	end
	function command.message________(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile_______(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--logfile", value.path }, { value })
	end
	function command.none_()
		--: returns(OfHg)
		return made({ "--none" }, {})
	end
	function command.series()
		--: returns(OfHg)
		return made({ "--series" }, {})
	end
	function command.pop()
		--: returns(OfHg)
		return made({ "--pop" }, {})
	end
	function command.reapply()
		--: returns(OfHg)
		return made({ "--reapply" }, {})
	end
	function command.missing()
		--: returns(OfHg)
		return made({ "--missing" }, {})
	end
	function command.summary___()
		--: returns(OfHg)
		return made({ "--summary" }, {})
	end
	function command.summary____()
		--: returns(OfHg)
		return made({ "--summary" }, {})
	end
	function command.first()
		--: returns(OfHg)
		return made({ "--first" }, {})
	end
	function command.summary_____()
		--: returns(OfHg)
		return made({ "--summary" }, {})
	end
	function command.text_()
		--: returns(OfHg)
		return made({ "--text" }, {})
	end
	function command.binary()
		--: returns(OfHg)
		return made({ "--binary" }, {})
	end
	function command.nodates()
		--: returns(OfHg)
		return made({ "--nodates" }, {})
	end
	function command.noprefix()
		--: returns(OfHg)
		return made({ "--noprefix" }, {})
	end
	function command.show_function()
		--: returns(OfHg)
		return made({ "--show-function" }, {})
	end
	function command.reverse()
		--: returns(OfHg)
		return made({ "--reverse" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfHg)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfHg)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfHg)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfHg)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfHg)
		return made({ "--unified", words.text_from_number(value) }, {  })
	end
	function command.root(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--root", value.path }, { value })
	end
	function command.existing()
		--: returns(OfHg)
		return made({ "--existing" }, {})
	end
	function command.name___(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.force________()
		--: returns(OfHg)
		return made({ "--force" }, {})
	end
	function command.push()
		--: returns(OfHg)
		return made({ "--push" }, {})
	end
	function command.addinclude(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--addinclude", words.checked_text(value) }, {  })
	end
	function command.removeinclude(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--removeinclude", words.checked_text(value) }, {  })
	end
	function command.auto_remove_includes()
		--: returns(OfHg)
		return made({ "--auto-remove-includes" }, {})
	end
	function command.addexclude(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--addexclude", words.checked_text(value) }, {  })
	end
	function command.import_rules(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--import-rules", words.checked_text(value) }, {  })
	end
	function command.removeexclude(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--removeexclude", words.checked_text(value) }, {  })
	end
	function command.clear()
		--: returns(OfHg)
		return made({ "--clear" }, {})
	end
	function command.force_delete_local_changes()
		--: returns(OfHg)
		return made({ "--force-delete-local-changes" }, {})
	end
	function command.backup()
		--: returns(OfHg)
		return made({ "--backup" }, {})
	end
	function command.update_working_copy()
		--: returns(OfHg)
		return made({ "--update-working-copy" }, {})
	end
	function command.ssh___(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--ssh", words.checked_text(value) }, {  })
	end
	function command.plain()
		--: returns(OfHg)
		return made({ "--plain" }, {})
	end
	function command.outgoing_()
		--: returns(OfHg)
		return made({ "--outgoing" }, {})
	end
	function command.bundle()
		--: returns(OfHg)
		return made({ "--bundle" }, {})
	end
	function command.bookmark(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--bookmark", words.checked_text(value) }, {  })
	end
	function command.bundlename(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--bundlename", words.checked_text(value) }, {  })
	end
	function command.intro()
		--: returns(OfHg)
		return made({ "--intro" }, {})
	end
	function command.body()
		--: returns(OfHg)
		return made({ "--body" }, {})
	end
	function command.attach()
		--: returns(OfHg)
		return made({ "--attach" }, {})
	end
	function command.inline()
		--: returns(OfHg)
		return made({ "--inline" }, {})
	end
	function command.bcc(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--bcc", words.checked_text(value) }, {  })
	end
	function command.cc(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--cc", words.checked_text(value) }, {  })
	end
	function command.diffstat_()
		--: returns(OfHg)
		return made({ "--diffstat" }, {})
	end
	function command.desc(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--desc", value.path }, { value })
	end
	function command.from_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--from", words.checked_text(value) }, {  })
	end
	function command.test()
		--: returns(OfHg)
		return made({ "--test" }, {})
	end
	function command.mbox(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--mbox", value.path }, { value })
	end
	function command.reply_to(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--reply-to", words.checked_text(value) }, {  })
	end
	function command.subject(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--subject", words.checked_text(value) }, {  })
	end
	function command.in_reply_to(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--in-reply-to", words.checked_text(value) }, {  })
	end
	function command.flag(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--flag", words.checked_text(value) }, {  })
	end
	function command.to_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--to", words.checked_text(value) }, {  })
	end
	function command.ssh____(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--ssh", words.checked_text(value) }, {  })
	end
	function command.stack()
		--: returns(OfHg)
		return made({ "--stack" }, {})
	end
	function command.test_vcr(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--test-vcr", words.checked_text(value) }, {  })
	end
	function command.reviewer(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--reviewer", words.checked_text(value) }, {  })
	end
	function command.blocker(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--blocker", words.checked_text(value) }, {  })
	end
	function command.comment(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--comment", words.checked_text(value) }, {  })
	end
	function command.fold()
		--: returns(OfHg)
		return made({ "--fold" }, {})
	end
	function command.accept()
		--: returns(OfHg)
		return made({ "--accept" }, {})
	end
	function command.reject()
		--: returns(OfHg)
		return made({ "--reject" }, {})
	end
	function command.request_review()
		--: returns(OfHg)
		return made({ "--request-review" }, {})
	end
	function command.abandon()
		--: returns(OfHg)
		return made({ "--abandon" }, {})
	end
	function command.reclaim()
		--: returns(OfHg)
		return made({ "--reclaim" }, {})
	end
	function command.close()
		--: returns(OfHg)
		return made({ "--close" }, {})
	end
	function command.reopen()
		--: returns(OfHg)
		return made({ "--reopen" }, {})
	end
	function command.plan_changes()
		--: returns(OfHg)
		return made({ "--plan-changes" }, {})
	end
	function command.resign()
		--: returns(OfHg)
		return made({ "--resign" }, {})
	end
	function command.commandeer()
		--: returns(OfHg)
		return made({ "--commandeer" }, {})
	end
	function command.comment_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--comment", words.checked_text(value) }, {  })
	end
	function command.source_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--source", words.checked_text(value) }, {  })
	end
	function command.base_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--base", words.checked_text(value) }, {  })
	end
	function command.dest(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--dest", words.checked_text(value) }, {  })
	end
	function command.collapse()
		--: returns(OfHg)
		return made({ "--collapse" }, {})
	end
	function command.message_________(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.edit______()
		--: returns(OfHg)
		return made({ "--edit" }, {})
	end
	function command.logfile________(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--logfile", value.path }, { value })
	end
	function command.keep___()
		--: returns(OfHg)
		return made({ "--keep" }, {})
	end
	function command.keepbranches()
		--: returns(OfHg)
		return made({ "--keepbranches" }, {})
	end
	function command.detach()
		--: returns(OfHg)
		return made({ "--detach" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.stop()
		--: returns(OfHg)
		return made({ "--stop" }, {})
	end
	function command.continue_()
		--: returns(OfHg)
		return made({ "--continue" }, {})
	end
	function command.abort_()
		--: returns(OfHg)
		return made({ "--abort" }, {})
	end
	function command.auto_orphans(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--auto-orphans", words.checked_text(value) }, {  })
	end
	function command.addremove__()
		--: returns(OfHg)
		return made({ "--addremove" }, {})
	end
	function command.edit_______()
		--: returns(OfHg)
		return made({ "--edit" }, {})
	end
	function command.message__________(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile_________(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date_________(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user________(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.ignore_all_space_()
		--: returns(OfHg)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change_()
		--: returns(OfHg)
		return made({ "--ignore-space-change" }, {})
	end
	function command.check()
		--: returns(OfHg)
		return made({ "--check" }, {})
	end
	function command.list___()
		--: returns(OfHg)
		return made({ "--list" }, {})
	end
	function command.repack()
		--: returns(OfHg)
		return made({ "--repack" }, {})
	end
	function command.base__(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--base", words.checked_text(value) }, {  })
	end
	function command.incremental()
		--: returns(OfHg)
		return made({ "--incremental" }, {})
	end
	function command.packsonly()
		--: returns(OfHg)
		return made({ "--packsonly" }, {})
	end
	function command.decompress()
		--: returns(OfHg)
		return made({ "--decompress" }, {})
	end
	function command.noupdate_()
		--: returns(OfHg)
		return made({ "--noupdate" }, {})
	end
	function command.bookmarks()
		--: returns(OfHg)
		return made({ "--bookmarks" }, {})
	end
	function command.relative()
		--: returns(OfHg)
		return made({ "--relative" }, {})
	end
	function command.rebase()
		--: returns(OfHg)
		return made({ "--rebase" }, {})
	end
	function command.date__________(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user_________(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.force_________()
		--: returns(OfHg)
		return made({ "--force" }, {})
	end
	function command.nobackup()
		--: returns(OfHg)
		return made({ "--nobackup" }, {})
	end
	function command.keep____()
		--: returns(OfHg)
		return made({ "--keep" }, {})
	end
	function command.bookmark_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--bookmark", words.checked_text(value) }, {  })
	end
	function command.soft()
		--: returns(OfHg)
		return made({ "--soft" }, {})
	end
	function command.permit_empty_revset()
		--: returns(OfHg)
		return made({ "--permit-empty-revset" }, {})
	end
	function command.source__(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--source", words.checked_text(value) }, {  })
	end
	function command.branch_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.all____()
		--: returns(OfHg)
		return made({ "--all" }, {})
	end
	function command.prune_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--prune", words.checked_text(value) }, {  })
	end
	function command.merge_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--merge", words.checked_text(value) }, {  })
	end
	function command.parent(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--parent", words.checked_text(value) }, {  })
	end
	function command.edit________()
		--: returns(OfHg)
		return made({ "--edit" }, {})
	end
	function command.log()
		--: returns(OfHg)
		return made({ "--log" }, {})
	end
	function command.continue__()
		--: returns(OfHg)
		return made({ "--continue" }, {})
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--filter", words.checked_text(value) }, {  })
	end
	function command.allow_dirty_working_copy()
		--: returns(OfHg)
		return made({ "--allow-dirty-working-copy" }, {})
	end
	function command.note_(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--note", words.checked_text(value) }, {  })
	end
	function command.message___________(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile__________(value)
		--: is(value, Place)
		--: returns(OfHg)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date___________(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user__________(value)
		--: is(value, String)
		--: returns(OfHg)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	M.itself = command
end

--: OfHgAbort = { is = "hg abort", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgAbort, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgAbort)
		return { is = "hg abort", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgAbort))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "abort" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgAbort)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgAbort)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgAbort)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfHgAbort)
		return made({ "--dry-run" }, {})
	end
	M.abort = command
end

--: OfHgAdd = { is = "hg add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgAdd)
		return { is = "hg add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgAdd)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgAdd)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.subrepos()
		--: returns(OfHgAdd)
		return made({ "--subrepos" }, {})
	end
	function command.dry_run()
		--: returns(OfHgAdd)
		return made({ "--dry-run" }, {})
	end
	M.add = command
end

--: OfHgAddremove = { is = "hg addremove", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgAddremove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgAddremove)
		return { is = "hg addremove", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgAddremove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "addremove" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgAddremove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgAddremove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgAddremove)
		return made({ words.checked_text(value) }, {})
	end
	function command.similarity(value)
		--: is(value, String)
		--: returns(OfHgAddremove)
		return made({ "--similarity", words.checked_text(value) }, {  })
	end
	function command.subrepos()
		--: returns(OfHgAddremove)
		return made({ "--subrepos" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgAddremove)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgAddremove)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfHgAddremove)
		return made({ "--dry-run" }, {})
	end
	M.addremove = command
end

--: OfHgAnnotate = { is = "hg annotate", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgAnnotate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgAnnotate)
		return { is = "hg annotate", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgAnnotate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "annotate" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgAnnotate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgAnnotate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgAnnotate)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgAnnotate)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.follow()
		--: returns(OfHgAnnotate)
		return made({ "--follow" }, {})
	end
	function command.no_follow()
		--: returns(OfHgAnnotate)
		return made({ "--no-follow" }, {})
	end
	function command.text_()
		--: returns(OfHgAnnotate)
		return made({ "--text" }, {})
	end
	function command.user()
		--: returns(OfHgAnnotate)
		return made({ "--user" }, {})
	end
	function command.file()
		--: returns(OfHgAnnotate)
		return made({ "--file" }, {})
	end
	function command.date()
		--: returns(OfHgAnnotate)
		return made({ "--date" }, {})
	end
	function command.number()
		--: returns(OfHgAnnotate)
		return made({ "--number" }, {})
	end
	function command.changeset()
		--: returns(OfHgAnnotate)
		return made({ "--changeset" }, {})
	end
	function command.line_number()
		--: returns(OfHgAnnotate)
		return made({ "--line-number" }, {})
	end
	function command.skip(value)
		--: is(value, String)
		--: returns(OfHgAnnotate)
		return made({ "--skip", words.checked_text(value) }, {  })
	end
	function command.line_range(value)
		--: is(value, String)
		--: returns(OfHgAnnotate)
		return made({ "--line-range", words.checked_text(value) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfHgAnnotate)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfHgAnnotate)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfHgAnnotate)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfHgAnnotate)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgAnnotate)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgAnnotate)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgAnnotate)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.annotate = command
end

--: OfHgArchive = { is = "hg archive", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgArchive, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgArchive)
		return { is = "hg archive", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgArchive))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "archive" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgArchive)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgArchive)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgArchive)
		return made({ words.checked_text(value) }, {})
	end
	function command.no_decode()
		--: returns(OfHgArchive)
		return made({ "--no-decode" }, {})
	end
	function command.prefix(value)
		--: is(value, String)
		--: returns(OfHgArchive)
		return made({ "--prefix", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgArchive)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfHgArchive)
		return made({ "--type", words.checked_text(value) }, {  })
	end
	function command.subrepos()
		--: returns(OfHgArchive)
		return made({ "--subrepos" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgArchive)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgArchive)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.archive = command
end

--: OfHgBackout = { is = "hg backout", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgBackout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgBackout)
		return { is = "hg backout", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgBackout))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "backout" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgBackout)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgBackout)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgBackout)
		return made({ words.checked_text(value) }, {})
	end
	function command.merge()
		--: returns(OfHgBackout)
		return made({ "--merge" }, {})
	end
	function command.commit()
		--: returns(OfHgBackout)
		return made({ "--commit" }, {})
	end
	function command.no_commit()
		--: returns(OfHgBackout)
		return made({ "--no-commit" }, {})
	end
	function command.parent(value)
		--: is(value, String)
		--: returns(OfHgBackout)
		return made({ "--parent", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgBackout)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.edit()
		--: returns(OfHgBackout)
		return made({ "--edit" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfHgBackout)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgBackout)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgBackout)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfHgBackout)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfHgBackout)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfHgBackout)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfHgBackout)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	M.backout = command
end

--: OfHgBisect = { is = "hg bisect", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgBisect)
		return { is = "hg bisect", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgBisect))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "bisect" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgBisect)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgBisect)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgBisect)
		return made({ words.checked_text(value) }, {})
	end
	function command.reset()
		--: returns(OfHgBisect)
		return made({ "--reset" }, {})
	end
	function command.good()
		--: returns(OfHgBisect)
		return made({ "--good" }, {})
	end
	function command.bad()
		--: returns(OfHgBisect)
		return made({ "--bad" }, {})
	end
	function command.skip()
		--: returns(OfHgBisect)
		return made({ "--skip" }, {})
	end
	function command.extend()
		--: returns(OfHgBisect)
		return made({ "--extend" }, {})
	end
	function command.command(value)
		--: is(value, String)
		--: returns(OfHgBisect)
		return made({ "--command", words.checked_text(value) }, {  })
	end
	function command.noupdate()
		--: returns(OfHgBisect)
		return made({ "--noupdate" }, {})
	end
	M.bisect = command
end

--: OfHgBook = { is = "hg book", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgBook, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgBook)
		return { is = "hg book", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgBook))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "book" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgBook)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgBook)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgBook)
		return made({ words.checked_text(value) }, {})
	end
	function command.r()
		--: returns(OfHgBook)
		return made({ "-r" }, {})
	end
	M.book = command
end

--: OfHgBookmarks = { is = "hg bookmarks", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgBookmarks, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgBookmarks)
		return { is = "hg bookmarks", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgBookmarks))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "bookmarks" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgBookmarks)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgBookmarks)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgBookmarks)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfHgBookmarks)
		return made({ "--force" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgBookmarks)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.delete()
		--: returns(OfHgBookmarks)
		return made({ "--delete" }, {})
	end
	function command.rename(value)
		--: is(value, String)
		--: returns(OfHgBookmarks)
		return made({ "--rename", words.checked_text(value) }, {  })
	end
	function command.inactive()
		--: returns(OfHgBookmarks)
		return made({ "--inactive" }, {})
	end
	function command.list()
		--: returns(OfHgBookmarks)
		return made({ "--list" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgBookmarks)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.bookmarks = command
end

--: OfHgBranch = { is = "hg branch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgBranch)
		return { is = "hg branch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgBranch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "branch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgBranch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgBranch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgBranch)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfHgBranch)
		return made({ "--force" }, {})
	end
	function command.clean()
		--: returns(OfHgBranch)
		return made({ "--clean" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgBranch)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	M.branch = command
end

--: OfHgBranches = { is = "hg branches", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgBranches, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgBranches)
		return { is = "hg branches", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgBranches))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "branches" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgBranches)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgBranches)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgBranches)
		return made({ words.checked_text(value) }, {})
	end
	function command.active()
		--: returns(OfHgBranches)
		return made({ "--active" }, {})
	end
	function command.closed()
		--: returns(OfHgBranches)
		return made({ "--closed" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgBranches)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgBranches)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.branches = command
end

--: OfHgBundle = { is = "hg bundle", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgBundle, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgBundle)
		return { is = "hg bundle", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgBundle))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "bundle" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgBundle)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgBundle)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgBundle)
		return made({ words.checked_text(value) }, {})
	end
	function command.exact()
		--: returns(OfHgBundle)
		return made({ "--exact" }, {})
	end
	function command.force()
		--: returns(OfHgBundle)
		return made({ "--force" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgBundle)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfHgBundle)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.base(value)
		--: is(value, String)
		--: returns(OfHgBundle)
		return made({ "--base", words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfHgBundle)
		return made({ "--all" }, {})
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfHgBundle)
		return made({ "--type", words.checked_text(value) }, {  })
	end
	function command.ssh(value)
		--: is(value, String)
		--: returns(OfHgBundle)
		return made({ "--ssh", words.checked_text(value) }, {  })
	end
	function command.remotecmd(value)
		--: is(value, String)
		--: returns(OfHgBundle)
		return made({ "--remotecmd", words.checked_text(value) }, {  })
	end
	function command.insecure()
		--: returns(OfHgBundle)
		return made({ "--insecure" }, {})
	end
	M.bundle = command
end

--: OfHgCat = { is = "hg cat", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgCat)
		return { is = "hg cat", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgCat))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "cat" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgCat)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgCat)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgCat)
		return made({ words.checked_text(value) }, {})
	end
	function command.output(value)
		--: is(value, String)
		--: returns(OfHgCat)
		return made({ "--output", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgCat)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.decode()
		--: returns(OfHgCat)
		return made({ "--decode" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgCat)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgCat)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgCat)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.cat = command
end

--: OfHgClone = { is = "hg clone", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgClone)
		return { is = "hg clone", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgClone))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "clone" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgClone)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgClone)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgClone)
		return made({ words.checked_text(value) }, {})
	end
	function command.noupdate()
		--: returns(OfHgClone)
		return made({ "--noupdate" }, {})
	end
	function command.updaterev(value)
		--: is(value, String)
		--: returns(OfHgClone)
		return made({ "--updaterev", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgClone)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfHgClone)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.pull()
		--: returns(OfHgClone)
		return made({ "--pull" }, {})
	end
	function command.uncompressed()
		--: returns(OfHgClone)
		return made({ "--uncompressed" }, {})
	end
	function command.stream()
		--: returns(OfHgClone)
		return made({ "--stream" }, {})
	end
	function command.ssh(value)
		--: is(value, String)
		--: returns(OfHgClone)
		return made({ "--ssh", words.checked_text(value) }, {  })
	end
	function command.remotecmd(value)
		--: is(value, String)
		--: returns(OfHgClone)
		return made({ "--remotecmd", words.checked_text(value) }, {  })
	end
	function command.insecure()
		--: returns(OfHgClone)
		return made({ "--insecure" }, {})
	end
	M.clone = command
end

--: OfHgCommit = { is = "hg commit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgCommit)
		return { is = "hg commit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgCommit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "commit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgCommit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgCommit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgCommit)
		return made({ words.checked_text(value) }, {})
	end
	function command.addremove()
		--: returns(OfHgCommit)
		return made({ "--addremove" }, {})
	end
	function command.close_branch()
		--: returns(OfHgCommit)
		return made({ "--close-branch" }, {})
	end
	function command.amend()
		--: returns(OfHgCommit)
		return made({ "--amend" }, {})
	end
	function command.secret()
		--: returns(OfHgCommit)
		return made({ "--secret" }, {})
	end
	function command.draft()
		--: returns(OfHgCommit)
		return made({ "--draft" }, {})
	end
	function command.edit()
		--: returns(OfHgCommit)
		return made({ "--edit" }, {})
	end
	function command.force_close_branch()
		--: returns(OfHgCommit)
		return made({ "--force-close-branch" }, {})
	end
	function command.interactive()
		--: returns(OfHgCommit)
		return made({ "--interactive" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgCommit)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgCommit)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfHgCommit)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfHgCommit)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfHgCommit)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfHgCommit)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.subrepos()
		--: returns(OfHgCommit)
		return made({ "--subrepos" }, {})
	end
	M.commit = command
end

--: OfHgConfig = { is = "hg config", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgConfig)
		return { is = "hg config", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgConfig))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "config" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgConfig)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgConfig)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgConfig)
		return made({ words.checked_text(value) }, {})
	end
	function command.untrusted()
		--: returns(OfHgConfig)
		return made({ "--untrusted" }, {})
	end
	function command.exp_all_known()
		--: returns(OfHgConfig)
		return made({ "--exp-all-known" }, {})
	end
	function command.edit()
		--: returns(OfHgConfig)
		return made({ "--edit" }, {})
	end
	function command.local_()
		--: returns(OfHgConfig)
		return made({ "--local" }, {})
	end
	function command.source()
		--: returns(OfHgConfig)
		return made({ "--source" }, {})
	end
	function command.shared()
		--: returns(OfHgConfig)
		return made({ "--shared" }, {})
	end
	function command.non_shared()
		--: returns(OfHgConfig)
		return made({ "--non-shared" }, {})
	end
	function command.global()
		--: returns(OfHgConfig)
		return made({ "--global" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgConfig)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.config = command
end

--: OfHgContinue = { is = "hg continue", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgContinue, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgContinue)
		return { is = "hg continue", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgContinue))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "continue" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgContinue)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgContinue)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgContinue)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfHgContinue)
		return made({ "--dry-run" }, {})
	end
	M.continue = command
end

--: OfHgCopy = { is = "hg copy", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgCopy, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgCopy)
		return { is = "hg copy", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgCopy))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "copy" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgCopy)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgCopy)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgCopy)
		return made({ words.checked_text(value) }, {})
	end
	function command.forget(value)
		--: is(value, String)
		--: returns(OfHgCopy)
		return made({ "--forget", words.checked_text(value) }, {  })
	end
	function command.after()
		--: returns(OfHgCopy)
		return made({ "--after" }, {})
	end
	function command.at_rev(value)
		--: is(value, String)
		--: returns(OfHgCopy)
		return made({ "--at-rev", words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfHgCopy)
		return made({ "--force" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgCopy)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgCopy)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfHgCopy)
		return made({ "--dry-run" }, {})
	end
	M.copy = command
end

--: OfHgDiff = { is = "hg diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgDiff)
		return { is = "hg diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgDiff)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfHgDiff)
		return made({ "--from", words.checked_text(value) }, {  })
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfHgDiff)
		return made({ "--to", words.checked_text(value) }, {  })
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfHgDiff)
		return made({ "--change", words.checked_text(value) }, {  })
	end
	function command.ignore_changes_from_ancestors()
		--: returns(OfHgDiff)
		return made({ "--ignore-changes-from-ancestors" }, {})
	end
	function command.text_()
		--: returns(OfHgDiff)
		return made({ "--text" }, {})
	end
	function command.git()
		--: returns(OfHgDiff)
		return made({ "--git" }, {})
	end
	function command.binary()
		--: returns(OfHgDiff)
		return made({ "--binary" }, {})
	end
	function command.nodates()
		--: returns(OfHgDiff)
		return made({ "--nodates" }, {})
	end
	function command.noprefix()
		--: returns(OfHgDiff)
		return made({ "--noprefix" }, {})
	end
	function command.show_function()
		--: returns(OfHgDiff)
		return made({ "--show-function" }, {})
	end
	function command.reverse()
		--: returns(OfHgDiff)
		return made({ "--reverse" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfHgDiff)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfHgDiff)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfHgDiff)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfHgDiff)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfHgDiff)
		return made({ "--unified", words.text_from_number(value) }, {  })
	end
	function command.stat()
		--: returns(OfHgDiff)
		return made({ "--stat" }, {})
	end
	function command.root(value)
		--: is(value, Place)
		--: returns(OfHgDiff)
		return made({ "--root", value.path }, { value })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgDiff)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgDiff)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.subrepos()
		--: returns(OfHgDiff)
		return made({ "--subrepos" }, {})
	end
	M.diff = command
end

--: OfHgExport = { is = "hg export", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgExport)
		return { is = "hg export", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgExport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "export" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgExport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgExport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgExport)
		return made({ words.checked_text(value) }, {})
	end
	function command.bookmark(value)
		--: is(value, String)
		--: returns(OfHgExport)
		return made({ "--bookmark", words.checked_text(value) }, {  })
	end
	function command.output(value)
		--: is(value, String)
		--: returns(OfHgExport)
		return made({ "--output", words.checked_text(value) }, {  })
	end
	function command.switch_parent()
		--: returns(OfHgExport)
		return made({ "--switch-parent" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgExport)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.text_()
		--: returns(OfHgExport)
		return made({ "--text" }, {})
	end
	function command.git()
		--: returns(OfHgExport)
		return made({ "--git" }, {})
	end
	function command.binary()
		--: returns(OfHgExport)
		return made({ "--binary" }, {})
	end
	function command.nodates()
		--: returns(OfHgExport)
		return made({ "--nodates" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgExport)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.export = command
end

--: OfHgFiles = { is = "hg files", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgFiles)
		return { is = "hg files", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgFiles))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "files" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgFiles)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgFiles)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgFiles)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgFiles)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.print0()
		--: returns(OfHgFiles)
		return made({ "--print0" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgFiles)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgFiles)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgFiles)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.subrepos()
		--: returns(OfHgFiles)
		return made({ "--subrepos" }, {})
	end
	M.files = command
end

--: OfHgForget = { is = "hg forget", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgForget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgForget)
		return { is = "hg forget", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgForget))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "forget" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgForget)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgForget)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgForget)
		return made({ words.checked_text(value) }, {})
	end
	function command.interactive()
		--: returns(OfHgForget)
		return made({ "--interactive" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgForget)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgForget)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfHgForget)
		return made({ "--dry-run" }, {})
	end
	M.forget = command
end

--: OfHgGraft = { is = "hg graft", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgGraft, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgGraft)
		return { is = "hg graft", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgGraft))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "graft" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgGraft)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgGraft)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgGraft)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgGraft)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.base(value)
		--: is(value, String)
		--: returns(OfHgGraft)
		return made({ "--base", words.checked_text(value) }, {  })
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfHgGraft)
		return made({ "--to", words.checked_text(value) }, {  })
	end
	function command.continue()
		--: returns(OfHgGraft)
		return made({ "--continue" }, {})
	end
	function command.stop()
		--: returns(OfHgGraft)
		return made({ "--stop" }, {})
	end
	function command.abort()
		--: returns(OfHgGraft)
		return made({ "--abort" }, {})
	end
	function command.edit()
		--: returns(OfHgGraft)
		return made({ "--edit" }, {})
	end
	function command.log()
		--: returns(OfHgGraft)
		return made({ "--log" }, {})
	end
	function command.no_commit()
		--: returns(OfHgGraft)
		return made({ "--no-commit" }, {})
	end
	function command.force()
		--: returns(OfHgGraft)
		return made({ "--force" }, {})
	end
	function command.currentdate()
		--: returns(OfHgGraft)
		return made({ "--currentdate" }, {})
	end
	function command.currentuser()
		--: returns(OfHgGraft)
		return made({ "--currentuser" }, {})
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfHgGraft)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfHgGraft)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfHgGraft)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfHgGraft)
		return made({ "--dry-run" }, {})
	end
	M.graft = command
end

--: OfHgGrep = { is = "hg grep", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgGrep, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgGrep)
		return { is = "hg grep", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgGrep))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "grep" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgGrep)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgGrep)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgGrep)
		return made({ words.checked_text(value) }, {})
	end
	function command.print0()
		--: returns(OfHgGrep)
		return made({ "--print0" }, {})
	end
	function command.all()
		--: returns(OfHgGrep)
		return made({ "--all" }, {})
	end
	function command.diff()
		--: returns(OfHgGrep)
		return made({ "--diff" }, {})
	end
	function command.text_()
		--: returns(OfHgGrep)
		return made({ "--text" }, {})
	end
	function command.follow()
		--: returns(OfHgGrep)
		return made({ "--follow" }, {})
	end
	function command.ignore_case()
		--: returns(OfHgGrep)
		return made({ "--ignore-case" }, {})
	end
	function command.files_with_matches()
		--: returns(OfHgGrep)
		return made({ "--files-with-matches" }, {})
	end
	function command.line_number()
		--: returns(OfHgGrep)
		return made({ "--line-number" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgGrep)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.all_files()
		--: returns(OfHgGrep)
		return made({ "--all-files" }, {})
	end
	function command.user()
		--: returns(OfHgGrep)
		return made({ "--user" }, {})
	end
	function command.date()
		--: returns(OfHgGrep)
		return made({ "--date" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgGrep)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgGrep)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgGrep)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.grep = command
end

--: OfHgHeads = { is = "hg heads", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgHeads, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgHeads)
		return { is = "hg heads", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgHeads))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "heads" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgHeads)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgHeads)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgHeads)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgHeads)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.topo()
		--: returns(OfHgHeads)
		return made({ "--topo" }, {})
	end
	function command.active()
		--: returns(OfHgHeads)
		return made({ "--active" }, {})
	end
	function command.closed()
		--: returns(OfHgHeads)
		return made({ "--closed" }, {})
	end
	function command.style(value)
		--: is(value, String)
		--: returns(OfHgHeads)
		return made({ "--style", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgHeads)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.heads = command
end

--: OfHgHelp = { is = "hg help", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgHelp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgHelp)
		return { is = "hg help", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgHelp))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "help" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgHelp)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgHelp)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgHelp)
		return made({ words.checked_text(value) }, {})
	end
	function command.extension()
		--: returns(OfHgHelp)
		return made({ "--extension" }, {})
	end
	function command.command()
		--: returns(OfHgHelp)
		return made({ "--command" }, {})
	end
	function command.keyword()
		--: returns(OfHgHelp)
		return made({ "--keyword" }, {})
	end
	function command.system(value)
		--: is(value, String)
		--: returns(OfHgHelp)
		return made({ "--system", words.checked_text(value) }, {  })
	end
	M.help = command
end

--: OfHgIdentify = { is = "hg identify", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgIdentify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgIdentify)
		return { is = "hg identify", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgIdentify))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "identify" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgIdentify)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgIdentify)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgIdentify)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgIdentify)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.num()
		--: returns(OfHgIdentify)
		return made({ "--num" }, {})
	end
	function command.id()
		--: returns(OfHgIdentify)
		return made({ "--id" }, {})
	end
	function command.branch()
		--: returns(OfHgIdentify)
		return made({ "--branch" }, {})
	end
	function command.tags()
		--: returns(OfHgIdentify)
		return made({ "--tags" }, {})
	end
	function command.bookmarks()
		--: returns(OfHgIdentify)
		return made({ "--bookmarks" }, {})
	end
	function command.ssh(value)
		--: is(value, String)
		--: returns(OfHgIdentify)
		return made({ "--ssh", words.checked_text(value) }, {  })
	end
	function command.remotecmd(value)
		--: is(value, String)
		--: returns(OfHgIdentify)
		return made({ "--remotecmd", words.checked_text(value) }, {  })
	end
	function command.insecure()
		--: returns(OfHgIdentify)
		return made({ "--insecure" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgIdentify)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.identify = command
end

--: OfHgImport = { is = "hg import", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgImport)
		return { is = "hg import", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgImport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "import" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgImport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgImport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgImport)
		return made({ words.checked_text(value) }, {})
	end
	function command.strip(value)
		--: is(value, Number)
		--: returns(OfHgImport)
		return made({ "--strip", words.text_from_number(value) }, {  })
	end
	function command.base(value)
		--: is(value, Place)
		--: returns(OfHgImport)
		return made({ "--base", value.path }, { value })
	end
	function command.secret()
		--: returns(OfHgImport)
		return made({ "--secret" }, {})
	end
	function command.edit()
		--: returns(OfHgImport)
		return made({ "--edit" }, {})
	end
	function command.force()
		--: returns(OfHgImport)
		return made({ "--force" }, {})
	end
	function command.no_commit()
		--: returns(OfHgImport)
		return made({ "--no-commit" }, {})
	end
	function command.bypass()
		--: returns(OfHgImport)
		return made({ "--bypass" }, {})
	end
	function command.partial()
		--: returns(OfHgImport)
		return made({ "--partial" }, {})
	end
	function command.exact()
		--: returns(OfHgImport)
		return made({ "--exact" }, {})
	end
	function command.prefix(value)
		--: is(value, Place)
		--: returns(OfHgImport)
		return made({ "--prefix", value.path }, { value })
	end
	function command.import_branch()
		--: returns(OfHgImport)
		return made({ "--import-branch" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfHgImport)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfHgImport)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfHgImport)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfHgImport)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.similarity(value)
		--: is(value, String)
		--: returns(OfHgImport)
		return made({ "--similarity", words.checked_text(value) }, {  })
	end
	M.import = command
end

--: OfHgIncoming = { is = "hg incoming", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgIncoming, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgIncoming)
		return { is = "hg incoming", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgIncoming))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "incoming" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgIncoming)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgIncoming)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgIncoming)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfHgIncoming)
		return made({ "--force" }, {})
	end
	function command.newest_first()
		--: returns(OfHgIncoming)
		return made({ "--newest-first" }, {})
	end
	function command.bundle(value)
		--: is(value, Place)
		--: returns(OfHgIncoming)
		return made({ "--bundle", value.path }, { value })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgIncoming)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.bookmarks()
		--: returns(OfHgIncoming)
		return made({ "--bookmarks" }, {})
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfHgIncoming)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.remote_hidden()
		--: returns(OfHgIncoming)
		return made({ "--remote-hidden" }, {})
	end
	function command.patch()
		--: returns(OfHgIncoming)
		return made({ "--patch" }, {})
	end
	function command.git()
		--: returns(OfHgIncoming)
		return made({ "--git" }, {})
	end
	function command.limit(value)
		--: is(value, Number)
		--: returns(OfHgIncoming)
		return made({ "--limit", words.text_from_number(value) }, {  })
	end
	function command.no_merges()
		--: returns(OfHgIncoming)
		return made({ "--no-merges" }, {})
	end
	function command.stat()
		--: returns(OfHgIncoming)
		return made({ "--stat" }, {})
	end
	function command.graph()
		--: returns(OfHgIncoming)
		return made({ "--graph" }, {})
	end
	function command.style(value)
		--: is(value, String)
		--: returns(OfHgIncoming)
		return made({ "--style", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgIncoming)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.ssh(value)
		--: is(value, String)
		--: returns(OfHgIncoming)
		return made({ "--ssh", words.checked_text(value) }, {  })
	end
	function command.remotecmd(value)
		--: is(value, String)
		--: returns(OfHgIncoming)
		return made({ "--remotecmd", words.checked_text(value) }, {  })
	end
	function command.insecure()
		--: returns(OfHgIncoming)
		return made({ "--insecure" }, {})
	end
	function command.subrepos()
		--: returns(OfHgIncoming)
		return made({ "--subrepos" }, {})
	end
	M.incoming = command
end

--: OfHgInit = { is = "hg init", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgInit)
		return { is = "hg init", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgInit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "init" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgInit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgInit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgInit)
		return made({ words.checked_text(value) }, {})
	end
	function command.ssh(value)
		--: is(value, String)
		--: returns(OfHgInit)
		return made({ "--ssh", words.checked_text(value) }, {  })
	end
	function command.remotecmd(value)
		--: is(value, String)
		--: returns(OfHgInit)
		return made({ "--remotecmd", words.checked_text(value) }, {  })
	end
	function command.insecure()
		--: returns(OfHgInit)
		return made({ "--insecure" }, {})
	end
	M.init = command
end

--: OfHgLocate = { is = "hg locate", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgLocate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgLocate)
		return { is = "hg locate", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgLocate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "locate" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgLocate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgLocate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgLocate)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgLocate)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.print0()
		--: returns(OfHgLocate)
		return made({ "--print0" }, {})
	end
	function command.fullpath()
		--: returns(OfHgLocate)
		return made({ "--fullpath" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgLocate)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgLocate)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.locate = command
end

--: OfHgLog = { is = "hg log", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgLog)
		return { is = "hg log", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgLog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "log" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgLog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgLog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgLog)
		return made({ words.checked_text(value) }, {})
	end
	function command.follow()
		--: returns(OfHgLog)
		return made({ "--follow" }, {})
	end
	function command.follow_first()
		--: returns(OfHgLog)
		return made({ "--follow-first" }, {})
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfHgLog)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.copies()
		--: returns(OfHgLog)
		return made({ "--copies" }, {})
	end
	function command.keyword(value)
		--: is(value, String)
		--: returns(OfHgLog)
		return made({ "--keyword", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgLog)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.line_range(value)
		--: is(value, String)
		--: returns(OfHgLog)
		return made({ "--line-range", words.checked_text(value) }, {  })
	end
	function command.removed()
		--: returns(OfHgLog)
		return made({ "--removed" }, {})
	end
	function command.only_merges()
		--: returns(OfHgLog)
		return made({ "--only-merges" }, {})
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfHgLog)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.only_branch(value)
		--: is(value, String)
		--: returns(OfHgLog)
		return made({ "--only-branch", words.checked_text(value) }, {  })
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfHgLog)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.bookmark(value)
		--: is(value, String)
		--: returns(OfHgLog)
		return made({ "--bookmark", words.checked_text(value) }, {  })
	end
	function command.prune(value)
		--: is(value, String)
		--: returns(OfHgLog)
		return made({ "--prune", words.checked_text(value) }, {  })
	end
	function command.patch()
		--: returns(OfHgLog)
		return made({ "--patch" }, {})
	end
	function command.git()
		--: returns(OfHgLog)
		return made({ "--git" }, {})
	end
	function command.limit(value)
		--: is(value, Number)
		--: returns(OfHgLog)
		return made({ "--limit", words.text_from_number(value) }, {  })
	end
	function command.no_merges()
		--: returns(OfHgLog)
		return made({ "--no-merges" }, {})
	end
	function command.stat()
		--: returns(OfHgLog)
		return made({ "--stat" }, {})
	end
	function command.graph()
		--: returns(OfHgLog)
		return made({ "--graph" }, {})
	end
	function command.style(value)
		--: is(value, String)
		--: returns(OfHgLog)
		return made({ "--style", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgLog)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgLog)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgLog)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.log = command
end

--: OfHgManifest = { is = "hg manifest", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgManifest, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgManifest)
		return { is = "hg manifest", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgManifest))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "manifest" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgManifest)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgManifest)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgManifest)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgManifest)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfHgManifest)
		return made({ "--all" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgManifest)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.manifest = command
end

--: OfHgMerge = { is = "hg merge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgMerge)
		return { is = "hg merge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgMerge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "merge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgMerge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgMerge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgMerge)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfHgMerge)
		return made({ "--force" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgMerge)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.preview()
		--: returns(OfHgMerge)
		return made({ "--preview" }, {})
	end
	function command.abort()
		--: returns(OfHgMerge)
		return made({ "--abort" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfHgMerge)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	M.merge = command
end

--: OfHgNone = { is = "hg none", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgNone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgNone)
		return { is = "hg none", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgNone))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "none" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgNone)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgNone)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgNone)
		return made({ words.checked_text(value) }, {})
	end
	M.none = command
end

--: OfHgOutgoing = { is = "hg outgoing", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgOutgoing, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgOutgoing)
		return { is = "hg outgoing", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgOutgoing))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "outgoing" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgOutgoing)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgOutgoing)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgOutgoing)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfHgOutgoing)
		return made({ "--force" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgOutgoing)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.newest_first()
		--: returns(OfHgOutgoing)
		return made({ "--newest-first" }, {})
	end
	function command.bookmarks()
		--: returns(OfHgOutgoing)
		return made({ "--bookmarks" }, {})
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfHgOutgoing)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.patch()
		--: returns(OfHgOutgoing)
		return made({ "--patch" }, {})
	end
	function command.git()
		--: returns(OfHgOutgoing)
		return made({ "--git" }, {})
	end
	function command.limit(value)
		--: is(value, Number)
		--: returns(OfHgOutgoing)
		return made({ "--limit", words.text_from_number(value) }, {  })
	end
	function command.no_merges()
		--: returns(OfHgOutgoing)
		return made({ "--no-merges" }, {})
	end
	function command.stat()
		--: returns(OfHgOutgoing)
		return made({ "--stat" }, {})
	end
	function command.graph()
		--: returns(OfHgOutgoing)
		return made({ "--graph" }, {})
	end
	function command.style(value)
		--: is(value, String)
		--: returns(OfHgOutgoing)
		return made({ "--style", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgOutgoing)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.ssh(value)
		--: is(value, String)
		--: returns(OfHgOutgoing)
		return made({ "--ssh", words.checked_text(value) }, {  })
	end
	function command.remotecmd(value)
		--: is(value, String)
		--: returns(OfHgOutgoing)
		return made({ "--remotecmd", words.checked_text(value) }, {  })
	end
	function command.insecure()
		--: returns(OfHgOutgoing)
		return made({ "--insecure" }, {})
	end
	function command.subrepos()
		--: returns(OfHgOutgoing)
		return made({ "--subrepos" }, {})
	end
	M.outgoing = command
end

--: OfHgParents = { is = "hg parents", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgParents, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgParents)
		return { is = "hg parents", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgParents))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "parents" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgParents)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgParents)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgParents)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgParents)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.style(value)
		--: is(value, String)
		--: returns(OfHgParents)
		return made({ "--style", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgParents)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.parents = command
end

--: OfHgPaths = { is = "hg paths", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgPaths, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgPaths)
		return { is = "hg paths", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgPaths))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "paths" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgPaths)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgPaths)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgPaths)
		return made({ words.checked_text(value) }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgPaths)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.paths = command
end

--: OfHgPhase = { is = "hg phase", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgPhase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgPhase)
		return { is = "hg phase", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgPhase))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "phase" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgPhase)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgPhase)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgPhase)
		return made({ words.checked_text(value) }, {})
	end
	function command.public()
		--: returns(OfHgPhase)
		return made({ "--public" }, {})
	end
	function command.draft()
		--: returns(OfHgPhase)
		return made({ "--draft" }, {})
	end
	function command.secret()
		--: returns(OfHgPhase)
		return made({ "--secret" }, {})
	end
	function command.force()
		--: returns(OfHgPhase)
		return made({ "--force" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgPhase)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	M.phase = command
end

--: OfHgPull = { is = "hg pull", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgPull)
		return { is = "hg pull", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgPull))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "pull" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgPull)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgPull)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgPull)
		return made({ words.checked_text(value) }, {})
	end
	function command.update()
		--: returns(OfHgPull)
		return made({ "--update" }, {})
	end
	function command.force()
		--: returns(OfHgPull)
		return made({ "--force" }, {})
	end
	function command.confirm()
		--: returns(OfHgPull)
		return made({ "--confirm" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgPull)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.bookmark(value)
		--: is(value, String)
		--: returns(OfHgPull)
		return made({ "--bookmark", words.checked_text(value) }, {  })
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfHgPull)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.remote_hidden()
		--: returns(OfHgPull)
		return made({ "--remote-hidden" }, {})
	end
	function command.ssh(value)
		--: is(value, String)
		--: returns(OfHgPull)
		return made({ "--ssh", words.checked_text(value) }, {  })
	end
	function command.remotecmd(value)
		--: is(value, String)
		--: returns(OfHgPull)
		return made({ "--remotecmd", words.checked_text(value) }, {  })
	end
	function command.insecure()
		--: returns(OfHgPull)
		return made({ "--insecure" }, {})
	end
	M.pull = command
end

--: OfHgPurge = { is = "hg purge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgPurge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgPurge)
		return { is = "hg purge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgPurge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "purge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgPurge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgPurge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgPurge)
		return made({ words.checked_text(value) }, {})
	end
	function command.abort_on_err()
		--: returns(OfHgPurge)
		return made({ "--abort-on-err" }, {})
	end
	function command.all()
		--: returns(OfHgPurge)
		return made({ "--all" }, {})
	end
	function command.ignored()
		--: returns(OfHgPurge)
		return made({ "--ignored" }, {})
	end
	function command.dirs()
		--: returns(OfHgPurge)
		return made({ "--dirs" }, {})
	end
	function command.files()
		--: returns(OfHgPurge)
		return made({ "--files" }, {})
	end
	function command.print()
		--: returns(OfHgPurge)
		return made({ "--print" }, {})
	end
	function command.print0()
		--: returns(OfHgPurge)
		return made({ "--print0" }, {})
	end
	function command.confirm()
		--: returns(OfHgPurge)
		return made({ "--confirm" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgPurge)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgPurge)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.purge = command
end

--: OfHgPush = { is = "hg push", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgPush)
		return { is = "hg push", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgPush))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "push" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgPush)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgPush)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgPush)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfHgPush)
		return made({ "--force" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgPush)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.bookmark(value)
		--: is(value, String)
		--: returns(OfHgPush)
		return made({ "--bookmark", words.checked_text(value) }, {  })
	end
	function command.all_bookmarks()
		--: returns(OfHgPush)
		return made({ "--all-bookmarks" }, {})
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfHgPush)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.new_branch()
		--: returns(OfHgPush)
		return made({ "--new-branch" }, {})
	end
	function command.pushvars(value)
		--: is(value, String)
		--: returns(OfHgPush)
		return made({ "--pushvars", words.checked_text(value) }, {  })
	end
	function command.publish()
		--: returns(OfHgPush)
		return made({ "--publish" }, {})
	end
	function command.ssh(value)
		--: is(value, String)
		--: returns(OfHgPush)
		return made({ "--ssh", words.checked_text(value) }, {  })
	end
	function command.remotecmd(value)
		--: is(value, String)
		--: returns(OfHgPush)
		return made({ "--remotecmd", words.checked_text(value) }, {  })
	end
	function command.insecure()
		--: returns(OfHgPush)
		return made({ "--insecure" }, {})
	end
	M.push = command
end

--: OfHgRecover = { is = "hg recover", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgRecover, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgRecover)
		return { is = "hg recover", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgRecover))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "recover" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgRecover)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgRecover)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgRecover)
		return made({ words.checked_text(value) }, {})
	end
	function command.verify()
		--: returns(OfHgRecover)
		return made({ "--verify" }, {})
	end
	M.recover = command
end

--: OfHgRemove = { is = "hg remove", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgRemove)
		return { is = "hg remove", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgRemove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "remove" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgRemove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgRemove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgRemove)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfHgRemove)
		return made({ "--force" }, {})
	end
	function command.after()
		--: returns(OfHgRemove)
		return made({ "--after" }, {})
	end
	function command.Af()
		--: returns(OfHgRemove)
		return made({ "-Af" }, {})
	end
	function command.subrepos()
		--: returns(OfHgRemove)
		return made({ "--subrepos" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgRemove)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgRemove)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfHgRemove)
		return made({ "--dry-run" }, {})
	end
	M.remove = command
end

--: OfHgRename = { is = "hg rename", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgRename)
		return { is = "hg rename", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgRename))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "rename" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgRename)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgRename)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgRename)
		return made({ words.checked_text(value) }, {})
	end
	function command.forget()
		--: returns(OfHgRename)
		return made({ "--forget" }, {})
	end
	function command.after()
		--: returns(OfHgRename)
		return made({ "--after" }, {})
	end
	function command.at_rev(value)
		--: is(value, String)
		--: returns(OfHgRename)
		return made({ "--at-rev", words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfHgRename)
		return made({ "--force" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgRename)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgRename)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfHgRename)
		return made({ "--dry-run" }, {})
	end
	M.rename = command
end

--: OfHgResolve = { is = "hg resolve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgResolve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgResolve)
		return { is = "hg resolve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgResolve))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "resolve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgResolve)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgResolve)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgResolve)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfHgResolve)
		return made({ "--all" }, {})
	end
	function command.list()
		--: returns(OfHgResolve)
		return made({ "--list" }, {})
	end
	function command.mark()
		--: returns(OfHgResolve)
		return made({ "--mark" }, {})
	end
	function command.unmark()
		--: returns(OfHgResolve)
		return made({ "--unmark" }, {})
	end
	function command.no_status()
		--: returns(OfHgResolve)
		return made({ "--no-status" }, {})
	end
	function command.re_merge()
		--: returns(OfHgResolve)
		return made({ "--re-merge" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfHgResolve)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgResolve)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgResolve)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgResolve)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.resolve = command
end

--: OfHgRevert = { is = "hg revert", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgRevert)
		return { is = "hg revert", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgRevert))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "revert" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgRevert)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgRevert)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgRevert)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfHgRevert)
		return made({ "--all" }, {})
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfHgRevert)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgRevert)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.no_backup()
		--: returns(OfHgRevert)
		return made({ "--no-backup" }, {})
	end
	function command.interactive()
		--: returns(OfHgRevert)
		return made({ "--interactive" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgRevert)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgRevert)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfHgRevert)
		return made({ "--dry-run" }, {})
	end
	M.revert = command
end

--: OfHgRollback = { is = "hg rollback", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgRollback, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgRollback)
		return { is = "hg rollback", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgRollback))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "rollback" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgRollback)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgRollback)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgRollback)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfHgRollback)
		return made({ "--dry-run" }, {})
	end
	function command.force()
		--: returns(OfHgRollback)
		return made({ "--force" }, {})
	end
	M.rollback = command
end

--: OfHgRoot = { is = "hg root", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgRoot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgRoot)
		return { is = "hg root", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgRoot))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "root" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgRoot)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgRoot)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgRoot)
		return made({ words.checked_text(value) }, {})
	end
	function command.share_source()
		--: returns(OfHgRoot)
		return made({ "--share-source" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgRoot)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.root = command
end

--: OfHgServe = { is = "hg serve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgServe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgServe)
		return { is = "hg serve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgServe))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "serve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgServe)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgServe)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgServe)
		return made({ words.checked_text(value) }, {})
	end
	function command.accesslog(value)
		--: is(value, Place)
		--: returns(OfHgServe)
		return made({ "--accesslog", value.path }, { value })
	end
	function command.daemon()
		--: returns(OfHgServe)
		return made({ "--daemon" }, {})
	end
	function command.daemon_postexec(value)
		--: is(value, String)
		--: returns(OfHgServe)
		return made({ "--daemon-postexec", words.checked_text(value) }, {  })
	end
	function command.errorlog(value)
		--: is(value, Place)
		--: returns(OfHgServe)
		return made({ "--errorlog", value.path }, { value })
	end
	function command.port(value)
		--: is(value, String)
		--: returns(OfHgServe)
		return made({ "--port", words.checked_text(value) }, {  })
	end
	function command.address(value)
		--: is(value, String)
		--: returns(OfHgServe)
		return made({ "--address", words.checked_text(value) }, {  })
	end
	function command.prefix(value)
		--: is(value, String)
		--: returns(OfHgServe)
		return made({ "--prefix", words.checked_text(value) }, {  })
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfHgServe)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.web_conf(value)
		--: is(value, Place)
		--: returns(OfHgServe)
		return made({ "--web-conf", value.path }, { value })
	end
	function command.webdir_conf(value)
		--: is(value, Place)
		--: returns(OfHgServe)
		return made({ "--webdir-conf", value.path }, { value })
	end
	function command.pid_file(value)
		--: is(value, Place)
		--: returns(OfHgServe)
		return made({ "--pid-file", value.path }, { value })
	end
	function command.stdio()
		--: returns(OfHgServe)
		return made({ "--stdio" }, {})
	end
	function command.cmdserver(value)
		--: is(value, String)
		--: returns(OfHgServe)
		return made({ "--cmdserver", words.checked_text(value) }, {  })
	end
	function command.templates(value)
		--: is(value, String)
		--: returns(OfHgServe)
		return made({ "--templates", words.checked_text(value) }, {  })
	end
	function command.style(value)
		--: is(value, String)
		--: returns(OfHgServe)
		return made({ "--style", words.checked_text(value) }, {  })
	end
	function command.ipv6()
		--: returns(OfHgServe)
		return made({ "--ipv6" }, {})
	end
	function command.certificate(value)
		--: is(value, Place)
		--: returns(OfHgServe)
		return made({ "--certificate", value.path }, { value })
	end
	function command.print_url()
		--: returns(OfHgServe)
		return made({ "--print-url" }, {})
	end
	function command.subrepos()
		--: returns(OfHgServe)
		return made({ "--subrepos" }, {})
	end
	M.serve = command
end

--: OfHgShelve = { is = "hg shelve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgShelve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgShelve)
		return { is = "hg shelve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgShelve))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "shelve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgShelve)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgShelve)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgShelve)
		return made({ words.checked_text(value) }, {})
	end
	function command.addremove()
		--: returns(OfHgShelve)
		return made({ "--addremove" }, {})
	end
	function command.unknown()
		--: returns(OfHgShelve)
		return made({ "--unknown" }, {})
	end
	function command.cleanup()
		--: returns(OfHgShelve)
		return made({ "--cleanup" }, {})
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfHgShelve)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.delete()
		--: returns(OfHgShelve)
		return made({ "--delete" }, {})
	end
	function command.edit()
		--: returns(OfHgShelve)
		return made({ "--edit" }, {})
	end
	function command.keep()
		--: returns(OfHgShelve)
		return made({ "--keep" }, {})
	end
	function command.list()
		--: returns(OfHgShelve)
		return made({ "--list" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfHgShelve)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfHgShelve)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.patch()
		--: returns(OfHgShelve)
		return made({ "--patch" }, {})
	end
	function command.interactive()
		--: returns(OfHgShelve)
		return made({ "--interactive" }, {})
	end
	function command.stat()
		--: returns(OfHgShelve)
		return made({ "--stat" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgShelve)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgShelve)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.shelve = command
end

--: OfHgStatus = { is = "hg status", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgStatus)
		return { is = "hg status", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgStatus))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "status" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgStatus)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgStatus)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgStatus)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfHgStatus)
		return made({ "--all" }, {})
	end
	function command.modified()
		--: returns(OfHgStatus)
		return made({ "--modified" }, {})
	end
	function command.added()
		--: returns(OfHgStatus)
		return made({ "--added" }, {})
	end
	function command.removed()
		--: returns(OfHgStatus)
		return made({ "--removed" }, {})
	end
	function command.deleted()
		--: returns(OfHgStatus)
		return made({ "--deleted" }, {})
	end
	function command.clean()
		--: returns(OfHgStatus)
		return made({ "--clean" }, {})
	end
	function command.unknown()
		--: returns(OfHgStatus)
		return made({ "--unknown" }, {})
	end
	function command.ignored()
		--: returns(OfHgStatus)
		return made({ "--ignored" }, {})
	end
	function command.no_status()
		--: returns(OfHgStatus)
		return made({ "--no-status" }, {})
	end
	function command.terse(value)
		--: is(value, String)
		--: returns(OfHgStatus)
		return made({ "--terse", words.checked_text(value) }, {  })
	end
	function command.copies()
		--: returns(OfHgStatus)
		return made({ "--copies" }, {})
	end
	function command.print0()
		--: returns(OfHgStatus)
		return made({ "--print0" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgStatus)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfHgStatus)
		return made({ "--change", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfHgStatus)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfHgStatus)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.subrepos()
		--: returns(OfHgStatus)
		return made({ "--subrepos" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgStatus)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.status = command
end

--: OfHgSummary = { is = "hg summary", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgSummary, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgSummary)
		return { is = "hg summary", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgSummary))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "summary" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgSummary)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgSummary)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgSummary)
		return made({ words.checked_text(value) }, {})
	end
	function command.remote()
		--: returns(OfHgSummary)
		return made({ "--remote" }, {})
	end
	M.summary = command
end

--: OfHgTag = { is = "hg tag", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgTag)
		return { is = "hg tag", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgTag))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "tag" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgTag)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgTag)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgTag)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfHgTag)
		return made({ "--force" }, {})
	end
	function command.local_()
		--: returns(OfHgTag)
		return made({ "--local" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgTag)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.remove()
		--: returns(OfHgTag)
		return made({ "--remove" }, {})
	end
	function command.edit()
		--: returns(OfHgTag)
		return made({ "--edit" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfHgTag)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfHgTag)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfHgTag)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	M.tag = command
end

--: OfHgTags = { is = "hg tags", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgTags, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgTags)
		return { is = "hg tags", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgTags))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "tags" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgTags)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgTags)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgTags)
		return made({ words.checked_text(value) }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgTags)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.tags = command
end

--: OfHgTip = { is = "hg tip", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgTip, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgTip)
		return { is = "hg tip", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgTip))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "tip" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgTip)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgTip)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgTip)
		return made({ words.checked_text(value) }, {})
	end
	function command.patch()
		--: returns(OfHgTip)
		return made({ "--patch" }, {})
	end
	function command.git()
		--: returns(OfHgTip)
		return made({ "--git" }, {})
	end
	function command.style(value)
		--: is(value, String)
		--: returns(OfHgTip)
		return made({ "--style", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgTip)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.tip = command
end

--: OfHgUnbundle = { is = "hg unbundle", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgUnbundle, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgUnbundle)
		return { is = "hg unbundle", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgUnbundle))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "unbundle" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgUnbundle)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgUnbundle)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgUnbundle)
		return made({ words.checked_text(value) }, {})
	end
	function command.update()
		--: returns(OfHgUnbundle)
		return made({ "--update" }, {})
	end
	function command.store_fingerprint()
		--: returns(OfHgUnbundle)
		return made({ "--store-fingerprint" }, {})
	end
	function command.shape_fingerprints()
		--: returns(OfHgUnbundle)
		return made({ "--shape-fingerprints" }, {})
	end
	function command.shape_patterns(value)
		--: is(value, String)
		--: returns(OfHgUnbundle)
		return made({ "--shape-patterns", words.checked_text(value) }, {  })
	end
	function command.shape_narrow_patterns(value)
		--: is(value, String)
		--: returns(OfHgUnbundle)
		return made({ "--shape-narrow-patterns", words.checked_text(value) }, {  })
	end
	function command.shape_files(value)
		--: is(value, String)
		--: returns(OfHgUnbundle)
		return made({ "--shape-files", words.checked_text(value) }, {  })
	end
	function command.shape_files_hidden(value)
		--: is(value, String)
		--: returns(OfHgUnbundle)
		return made({ "--shape-files-hidden", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgUnbundle)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.check(value)
		--: is(value, String)
		--: returns(OfHgUnbundle)
		return made({ "--check", words.checked_text(value) }, {  })
	end
	function command.option(value)
		--: is(value, String)
		--: returns(OfHgUnbundle)
		return made({ "--option", words.checked_text(value) }, {  })
	end
	M.unbundle = command
end

--: OfHgUnshelve = { is = "hg unshelve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgUnshelve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgUnshelve)
		return { is = "hg unshelve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgUnshelve))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "unshelve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgUnshelve)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgUnshelve)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgUnshelve)
		return made({ words.checked_text(value) }, {})
	end
	function command.abort()
		--: returns(OfHgUnshelve)
		return made({ "--abort" }, {})
	end
	function command.continue()
		--: returns(OfHgUnshelve)
		return made({ "--continue" }, {})
	end
	function command.interactive()
		--: returns(OfHgUnshelve)
		return made({ "--interactive" }, {})
	end
	function command.keep()
		--: returns(OfHgUnshelve)
		return made({ "--keep" }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfHgUnshelve)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfHgUnshelve)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfHgUnshelve)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	M.unshelve = command
end

--: OfHgUpdate = { is = "hg update", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgUpdate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgUpdate)
		return { is = "hg update", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgUpdate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "update" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgUpdate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgUpdate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgUpdate)
		return made({ words.checked_text(value) }, {})
	end
	function command.clean()
		--: returns(OfHgUpdate)
		return made({ "--clean" }, {})
	end
	function command.check()
		--: returns(OfHgUpdate)
		return made({ "--check" }, {})
	end
	function command.merge()
		--: returns(OfHgUpdate)
		return made({ "--merge" }, {})
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfHgUpdate)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgUpdate)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfHgUpdate)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	M.update = command
end

--: OfHgVerify = { is = "hg verify", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgVerify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgVerify)
		return { is = "hg verify", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgVerify))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "verify" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgVerify)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgVerify)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgVerify)
		return made({ words.checked_text(value) }, {})
	end
	function command.full()
		--: returns(OfHgVerify)
		return made({ "--full" }, {})
	end
	M.verify = command
end

--: OfHgVersion = { is = "hg version", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHgVersion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHgVersion)
		return { is = "hg version", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHgVersion))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hg", { "version" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHgVersion)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHgVersion)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHgVersion)
		return made({ words.checked_text(value) }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfHgVersion)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.purge_unknown()
		--: returns(OfHgVersion)
		return made({ "--purge-unknown" }, {})
	end
	function command.purge_ignored()
		--: returns(OfHgVersion)
		return made({ "--purge-ignored" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfHgVersion)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.source(value)
		--: is(value, String)
		--: returns(OfHgVersion)
		return made({ "--source", words.checked_text(value) }, {  })
	end
	function command.dest(value)
		--: is(value, String)
		--: returns(OfHgVersion)
		return made({ "--dest", words.checked_text(value) }, {  })
	end
	function command.initial_clone_minimal()
		--: returns(OfHgVersion)
		return made({ "--initial-clone-minimal" }, {})
	end
	M.version = command
end

return M
