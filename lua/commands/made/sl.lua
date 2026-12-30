-- Made by lua/commands/from_manuals/write_lua.lua from 101 sources, sl absorb.help to sl web.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfSl = { is = "sl", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSl, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSl)
		return { is = "sl", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSl))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSl)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSl)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSl)
		return made({ words.checked_text(value) }, {})
	end
	M.itself = command
end

--: OfSlAbsorb = { is = "sl absorb", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlAbsorb, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlAbsorb)
		return { is = "sl absorb", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlAbsorb))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "absorb" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlAbsorb)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlAbsorb)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlAbsorb)
		return made({ words.checked_text(value) }, {})
	end
	function command.apply_changes()
		--: returns(OfSlAbsorb)
		return made({ "--apply-changes" }, {})
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlAbsorb)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfSlAbsorb)
		return made({ "--dry-run" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfSlAbsorb)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlAbsorb)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlAbsorb)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.absorb = command
end

--: OfSlAdd = { is = "sl add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlAdd)
		return { is = "sl add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlAdd)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlAdd)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfSlAdd)
		return made({ "--dry-run" }, {})
	end
	function command.sparse()
		--: returns(OfSlAdd)
		return made({ "--sparse" }, {})
	end
	M.add = command
end

--: OfSlAddremove = { is = "sl addremove", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlAddremove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlAddremove)
		return { is = "sl addremove", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlAddremove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "addremove" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlAddremove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlAddremove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlAddremove)
		return made({ words.checked_text(value) }, {})
	end
	function command.similarity(value)
		--: is(value, String)
		--: returns(OfSlAddremove)
		return made({ "--similarity", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlAddremove)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlAddremove)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfSlAddremove)
		return made({ "--dry-run" }, {})
	end
	M.addremove = command
end

--: OfSlAmend = { is = "sl amend", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlAmend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlAmend)
		return { is = "sl amend", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlAmend))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "amend" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlAmend)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlAmend)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlAmend)
		return made({ words.checked_text(value) }, {})
	end
	function command.addremove()
		--: returns(OfSlAmend)
		return made({ "--addremove" }, {})
	end
	function command.edit()
		--: returns(OfSlAmend)
		return made({ "--edit" }, {})
	end
	function command.interactive()
		--: returns(OfSlAmend)
		return made({ "--interactive" }, {})
	end
	function command.no_move_detection()
		--: returns(OfSlAmend)
		return made({ "--no-move-detection" }, {})
	end
	function command.rebase()
		--: returns(OfSlAmend)
		return made({ "--rebase" }, {})
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfSlAmend)
		return made({ "--to", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfSlAmend)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlAmend)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlAmend)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSlAmend)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfSlAmend)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlAmend)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfSlAmend)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.stack()
		--: returns(OfSlAmend)
		return made({ "--stack" }, {})
	end
	M.amend = command
end

--: OfSlAnnotate = { is = "sl annotate", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlAnnotate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlAnnotate)
		return { is = "sl annotate", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlAnnotate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "annotate" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlAnnotate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlAnnotate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlAnnotate)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlAnnotate)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.no_follow()
		--: returns(OfSlAnnotate)
		return made({ "--no-follow" }, {})
	end
	function command.text_()
		--: returns(OfSlAnnotate)
		return made({ "--text" }, {})
	end
	function command.user()
		--: returns(OfSlAnnotate)
		return made({ "--user" }, {})
	end
	function command.file()
		--: returns(OfSlAnnotate)
		return made({ "--file" }, {})
	end
	function command.date()
		--: returns(OfSlAnnotate)
		return made({ "--date" }, {})
	end
	function command.number()
		--: returns(OfSlAnnotate)
		return made({ "--number" }, {})
	end
	function command.changeset()
		--: returns(OfSlAnnotate)
		return made({ "--changeset" }, {})
	end
	function command.line_number()
		--: returns(OfSlAnnotate)
		return made({ "--line-number" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfSlAnnotate)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfSlAnnotate)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfSlAnnotate)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfSlAnnotate)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlAnnotate)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlAnnotate)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.phabdiff()
		--: returns(OfSlAnnotate)
		return made({ "--phabdiff" }, {})
	end
	M.annotate = command
end

--: OfSlArchive = { is = "sl archive", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlArchive, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlArchive)
		return { is = "sl archive", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlArchive))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "archive" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlArchive)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlArchive)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlArchive)
		return made({ words.checked_text(value) }, {})
	end
	function command.prefix(value)
		--: is(value, String)
		--: returns(OfSlArchive)
		return made({ "--prefix", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlArchive)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfSlArchive)
		return made({ "--type", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlArchive)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlArchive)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.archive = command
end

--: OfSlBackout = { is = "sl backout", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlBackout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlBackout)
		return { is = "sl backout", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlBackout))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "backout" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlBackout)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlBackout)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlBackout)
		return made({ words.checked_text(value) }, {})
	end
	function command.merge()
		--: returns(OfSlBackout)
		return made({ "--merge" }, {})
	end
	function command.no_commit()
		--: returns(OfSlBackout)
		return made({ "--no-commit" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlBackout)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.edit()
		--: returns(OfSlBackout)
		return made({ "--edit" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfSlBackout)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlBackout)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlBackout)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSlBackout)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfSlBackout)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlBackout)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfSlBackout)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	M.backout = command
end

--: OfSlBisect = { is = "sl bisect", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlBisect)
		return { is = "sl bisect", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlBisect))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "bisect" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlBisect)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlBisect)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlBisect)
		return made({ words.checked_text(value) }, {})
	end
	function command.reset()
		--: returns(OfSlBisect)
		return made({ "--reset" }, {})
	end
	function command.good()
		--: returns(OfSlBisect)
		return made({ "--good" }, {})
	end
	function command.bad()
		--: returns(OfSlBisect)
		return made({ "--bad" }, {})
	end
	function command.skip()
		--: returns(OfSlBisect)
		return made({ "--skip" }, {})
	end
	function command.extend()
		--: returns(OfSlBisect)
		return made({ "--extend" }, {})
	end
	function command.command(value)
		--: is(value, String)
		--: returns(OfSlBisect)
		return made({ "--command", words.checked_text(value) }, {  })
	end
	function command.noupdate()
		--: returns(OfSlBisect)
		return made({ "--noupdate" }, {})
	end
	function command.nosparseskip()
		--: returns(OfSlBisect)
		return made({ "--nosparseskip" }, {})
	end
	M.bisect = command
end

--: OfSlBlackbox = { is = "sl blackbox", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlBlackbox, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlBlackbox)
		return { is = "sl blackbox", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlBlackbox))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "blackbox" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlBlackbox)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlBlackbox)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlBlackbox)
		return made({ words.checked_text(value) }, {})
	end
	function command.start()
		--: returns(OfSlBlackbox)
		return made({ "--start" }, {})
	end
	function command.end_(value)
		--: is(value, String)
		--: returns(OfSlBlackbox)
		return made({ "--end", words.checked_text(value) }, {  })
	end
	M.blackbox = command
end

--: OfSlBookmark = { is = "sl bookmark", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlBookmark, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlBookmark)
		return { is = "sl bookmark", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlBookmark))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "bookmark" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlBookmark)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlBookmark)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlBookmark)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfSlBookmark)
		return made({ "--force" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlBookmark)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.delete()
		--: returns(OfSlBookmark)
		return made({ "--delete" }, {})
	end
	function command.strip()
		--: returns(OfSlBookmark)
		return made({ "--strip" }, {})
	end
	function command.rename(value)
		--: is(value, String)
		--: returns(OfSlBookmark)
		return made({ "--rename", words.checked_text(value) }, {  })
	end
	function command.inactive()
		--: returns(OfSlBookmark)
		return made({ "--inactive" }, {})
	end
	function command.track(value)
		--: is(value, String)
		--: returns(OfSlBookmark)
		return made({ "--track", words.checked_text(value) }, {  })
	end
	function command.untrack()
		--: returns(OfSlBookmark)
		return made({ "--untrack" }, {})
	end
	function command.all()
		--: returns(OfSlBookmark)
		return made({ "--all" }, {})
	end
	function command.remote()
		--: returns(OfSlBookmark)
		return made({ "--remote" }, {})
	end
	function command.remote_path(value)
		--: is(value, String)
		--: returns(OfSlBookmark)
		return made({ "--remote-path", words.checked_text(value) }, {  })
	end
	function command.list_subscriptions()
		--: returns(OfSlBookmark)
		return made({ "--list-subscriptions" }, {})
	end
	M.bookmark = command
end

--: OfSlBranch = { is = "sl branch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlBranch)
		return { is = "sl branch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlBranch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "branch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlBranch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlBranch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlBranch)
		return made({ words.checked_text(value) }, {})
	end
	M.branch = command
end

--: OfSlBundle = { is = "sl bundle", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlBundle, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlBundle)
		return { is = "sl bundle", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlBundle))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "bundle" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlBundle)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlBundle)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlBundle)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfSlBundle)
		return made({ "--force" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlBundle)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.base(value)
		--: is(value, String)
		--: returns(OfSlBundle)
		return made({ "--base", words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfSlBundle)
		return made({ "--all" }, {})
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfSlBundle)
		return made({ "--type", words.checked_text(value) }, {  })
	end
	M.bundle = command
end

--: OfSlCat = { is = "sl cat", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlCat)
		return { is = "sl cat", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlCat))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "cat" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlCat)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlCat)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlCat)
		return made({ words.checked_text(value) }, {})
	end
	function command.output(value)
		--: is(value, String)
		--: returns(OfSlCat)
		return made({ "--output", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlCat)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlCat)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlCat)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.cat = command
end

--: OfSlCheckserverbookmark = { is = "sl checkserverbookmark", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlCheckserverbookmark, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlCheckserverbookmark)
		return { is = "sl checkserverbookmark", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlCheckserverbookmark))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "checkserverbookmark" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlCheckserverbookmark)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlCheckserverbookmark)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlCheckserverbookmark)
		return made({ words.checked_text(value) }, {})
	end
	function command.path_()
		--: returns(OfSlCheckserverbookmark)
		return made({ "--path" }, {})
	end
	function command.name()
		--: returns(OfSlCheckserverbookmark)
		return made({ "--name" }, {})
	end
	function command.hash()
		--: returns(OfSlCheckserverbookmark)
		return made({ "--hash" }, {})
	end
	function command.deleted()
		--: returns(OfSlCheckserverbookmark)
		return made({ "--deleted" }, {})
	end
	M.checkserverbookmark = command
end

--: OfSlChistedit = { is = "sl chistedit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlChistedit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlChistedit)
		return { is = "sl chistedit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlChistedit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "chistedit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlChistedit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlChistedit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlChistedit)
		return made({ words.checked_text(value) }, {})
	end
	function command.keep()
		--: returns(OfSlChistedit)
		return made({ "--keep" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlChistedit)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	M.chistedit = command
end

--: OfSlClean = { is = "sl clean", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlClean, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlClean)
		return { is = "sl clean", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlClean))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "clean" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlClean)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlClean)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlClean)
		return made({ words.checked_text(value) }, {})
	end
	function command.abort_on_err()
		--: returns(OfSlClean)
		return made({ "--abort-on-err" }, {})
	end
	function command.ignored()
		--: returns(OfSlClean)
		return made({ "--ignored" }, {})
	end
	function command.dirs()
		--: returns(OfSlClean)
		return made({ "--dirs" }, {})
	end
	function command.files()
		--: returns(OfSlClean)
		return made({ "--files" }, {})
	end
	function command.print()
		--: returns(OfSlClean)
		return made({ "--print" }, {})
	end
	function command.print0()
		--: returns(OfSlClean)
		return made({ "--print0" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlClean)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlClean)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.clean = command
end

--: OfSlClone = { is = "sl clone", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlClone)
		return { is = "sl clone", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlClone))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "clone" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlClone)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlClone)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlClone)
		return made({ words.checked_text(value) }, {})
	end
	function command.noupdate()
		--: returns(OfSlClone)
		return made({ "--noupdate" }, {})
	end
	function command.updaterev(value)
		--: is(value, String)
		--: returns(OfSlClone)
		return made({ "--updaterev", words.checked_text(value) }, {  })
	end
	function command.enable_profile(value)
		--: is(value, String)
		--: returns(OfSlClone)
		return made({ "--enable-profile", words.checked_text(value) }, {  })
	end
	M.clone = command
end

--: OfSlCommit = { is = "sl commit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlCommit)
		return { is = "sl commit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlCommit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "commit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlCommit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlCommit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlCommit)
		return made({ words.checked_text(value) }, {})
	end
	function command.addremove()
		--: returns(OfSlCommit)
		return made({ "--addremove" }, {})
	end
	function command.edit()
		--: returns(OfSlCommit)
		return made({ "--edit" }, {})
	end
	function command.interactive()
		--: returns(OfSlCommit)
		return made({ "--interactive" }, {})
	end
	function command.reuse_message(value)
		--: is(value, String)
		--: returns(OfSlCommit)
		return made({ "--reuse-message", words.checked_text(value) }, {  })
	end
	function command.no_move_detection()
		--: returns(OfSlCommit)
		return made({ "--no-move-detection" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlCommit)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlCommit)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSlCommit)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfSlCommit)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlCommit)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfSlCommit)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	M.commit = command
end

--: OfSlConfig = { is = "sl config", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlConfig)
		return { is = "sl config", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlConfig))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "config" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlConfig)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlConfig)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlConfig)
		return made({ words.checked_text(value) }, {})
	end
	function command.t(value)
		--: is(value, String)
		--: returns(OfSlConfig)
		return made({ "-t" .. words.checked_text(value) }, {  })
	end
	M.config = command
end

--: OfSlConfigfile = { is = "sl configfile", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlConfigfile, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlConfigfile)
		return { is = "sl configfile", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlConfigfile))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "configfile" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlConfigfile)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlConfigfile)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlConfigfile)
		return made({ words.checked_text(value) }, {})
	end
	function command.user()
		--: returns(OfSlConfigfile)
		return made({ "--user" }, {})
	end
	function command.local_()
		--: returns(OfSlConfigfile)
		return made({ "--local" }, {})
	end
	function command.system()
		--: returns(OfSlConfigfile)
		return made({ "--system" }, {})
	end
	M.configfile = command
end

--: OfSlCopy = { is = "sl copy", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlCopy, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlCopy)
		return { is = "sl copy", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlCopy))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "copy" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlCopy)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlCopy)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlCopy)
		return made({ words.checked_text(value) }, {})
	end
	function command.mark()
		--: returns(OfSlCopy)
		return made({ "--mark" }, {})
	end
	function command.amend()
		--: returns(OfSlCopy)
		return made({ "--amend" }, {})
	end
	function command.force()
		--: returns(OfSlCopy)
		return made({ "--force" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlCopy)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlCopy)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfSlCopy)
		return made({ "--dry-run" }, {})
	end
	M.copy = command
end

--: OfSlDiff = { is = "sl diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlDiff)
		return { is = "sl diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlDiff)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfSlDiff)
		return made({ "--change", words.checked_text(value) }, {  })
	end
	function command.text_()
		--: returns(OfSlDiff)
		return made({ "--text" }, {})
	end
	function command.git()
		--: returns(OfSlDiff)
		return made({ "--git" }, {})
	end
	function command.binary()
		--: returns(OfSlDiff)
		return made({ "--binary" }, {})
	end
	function command.nodates()
		--: returns(OfSlDiff)
		return made({ "--nodates" }, {})
	end
	function command.noprefix()
		--: returns(OfSlDiff)
		return made({ "--noprefix" }, {})
	end
	function command.show_function()
		--: returns(OfSlDiff)
		return made({ "--show-function" }, {})
	end
	function command.reverse()
		--: returns(OfSlDiff)
		return made({ "--reverse" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfSlDiff)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfSlDiff)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfSlDiff)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfSlDiff)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfSlDiff)
		return made({ "--unified", words.text_from_number(value) }, {  })
	end
	function command.stat()
		--: returns(OfSlDiff)
		return made({ "--stat" }, {})
	end
	function command.root(value)
		--: is(value, Place)
		--: returns(OfSlDiff)
		return made({ "--root", value.path }, { value })
	end
	function command.only_files_in_revs()
		--: returns(OfSlDiff)
		return made({ "--only-files-in-revs" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlDiff)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlDiff)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.sparse()
		--: returns(OfSlDiff)
		return made({ "--sparse" }, {})
	end
	M.diff = command
end

--: OfSlExport = { is = "sl export", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlExport)
		return { is = "sl export", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlExport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "export" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlExport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlExport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlExport)
		return made({ words.checked_text(value) }, {})
	end
	function command.output(value)
		--: is(value, String)
		--: returns(OfSlExport)
		return made({ "--output", words.checked_text(value) }, {  })
	end
	function command.switch_parent()
		--: returns(OfSlExport)
		return made({ "--switch-parent" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlExport)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.pattern(value)
		--: is(value, String)
		--: returns(OfSlExport)
		return made({ "--pattern", words.checked_text(value) }, {  })
	end
	function command.text_()
		--: returns(OfSlExport)
		return made({ "--text" }, {})
	end
	function command.git()
		--: returns(OfSlExport)
		return made({ "--git" }, {})
	end
	function command.binary()
		--: returns(OfSlExport)
		return made({ "--binary" }, {})
	end
	function command.nodates()
		--: returns(OfSlExport)
		return made({ "--nodates" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlExport)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlExport)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.export = command
end

--: OfSlFiles = { is = "sl files", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlFiles)
		return { is = "sl files", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlFiles))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "files" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlFiles)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlFiles)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlFiles)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlFiles)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.print0()
		--: returns(OfSlFiles)
		return made({ "--print0" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlFiles)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlFiles)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.files = command
end

--: OfSlFold = { is = "sl fold", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlFold, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlFold)
		return { is = "sl fold", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlFold))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "fold" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlFold)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlFold)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlFold)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlFold)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.exact()
		--: returns(OfSlFold)
		return made({ "--exact" }, {})
	end
	function command.from()
		--: returns(OfSlFold)
		return made({ "--from" }, {})
	end
	function command.no_rebase()
		--: returns(OfSlFold)
		return made({ "--no-rebase" }, {})
	end
	function command.reuse_message(value)
		--: is(value, String)
		--: returns(OfSlFold)
		return made({ "--reuse-message", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSlFold)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfSlFold)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlFold)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfSlFold)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	M.fold = command
end

--: OfSlForget = { is = "sl forget", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlForget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlForget)
		return { is = "sl forget", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlForget))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "forget" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlForget)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlForget)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlForget)
		return made({ words.checked_text(value) }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlForget)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlForget)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.forget = command
end

--: OfSlGithelp = { is = "sl githelp", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlGithelp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlGithelp)
		return { is = "sl githelp", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlGithelp))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "githelp" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlGithelp)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlGithelp)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlGithelp)
		return made({ words.checked_text(value) }, {})
	end
	M.githelp = command
end

--: OfSlGoto = { is = "sl goto", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlGoto, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlGoto)
		return { is = "sl goto", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlGoto))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "goto" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlGoto)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlGoto)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlGoto)
		return made({ words.checked_text(value) }, {})
	end
	function command.check()
		--: returns(OfSlGoto)
		return made({ "--check" }, {})
	end
	function command.clean()
		--: returns(OfSlGoto)
		return made({ "--clean" }, {})
	end
	function command.merge()
		--: returns(OfSlGoto)
		return made({ "--merge" }, {})
	end
	function command.clean_()
		--: returns(OfSlGoto)
		return made({ "--clean" }, {})
	end
	function command.check_()
		--: returns(OfSlGoto)
		return made({ "--check" }, {})
	end
	function command.merge_()
		--: returns(OfSlGoto)
		return made({ "--merge" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlGoto)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.inactive()
		--: returns(OfSlGoto)
		return made({ "--inactive" }, {})
	end
	function command.bookmark()
		--: returns(OfSlGoto)
		return made({ "--bookmark" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfSlGoto)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	M.goto_ = command
end

--: OfSlGraft = { is = "sl graft", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlGraft, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlGraft)
		return { is = "sl graft", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlGraft))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "graft" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlGraft)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlGraft)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlGraft)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlGraft)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.continue()
		--: returns(OfSlGraft)
		return made({ "--continue" }, {})
	end
	function command.abort()
		--: returns(OfSlGraft)
		return made({ "--abort" }, {})
	end
	function command.edit()
		--: returns(OfSlGraft)
		return made({ "--edit" }, {})
	end
	function command.log()
		--: returns(OfSlGraft)
		return made({ "--log" }, {})
	end
	function command.force()
		--: returns(OfSlGraft)
		return made({ "--force" }, {})
	end
	function command.currentdate()
		--: returns(OfSlGraft)
		return made({ "--currentdate" }, {})
	end
	function command.currentuser()
		--: returns(OfSlGraft)
		return made({ "--currentuser" }, {})
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlGraft)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfSlGraft)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfSlGraft)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfSlGraft)
		return made({ "--dry-run" }, {})
	end
	M.graft = command
end

--: OfSlGrep = { is = "sl grep", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlGrep, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlGrep)
		return { is = "sl grep", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlGrep))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "grep" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlGrep)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlGrep)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlGrep)
		return made({ words.checked_text(value) }, {})
	end
	function command.after_context(value)
		--: is(value, Number)
		--: returns(OfSlGrep)
		return made({ "--after-context", words.text_from_number(value) }, {  })
	end
	function command.before_context(value)
		--: is(value, Number)
		--: returns(OfSlGrep)
		return made({ "--before-context", words.text_from_number(value) }, {  })
	end
	function command.context(value)
		--: is(value, Number)
		--: returns(OfSlGrep)
		return made({ "--context", words.text_from_number(value) }, {  })
	end
	function command.ignore_case()
		--: returns(OfSlGrep)
		return made({ "--ignore-case" }, {})
	end
	function command.files_with_matches()
		--: returns(OfSlGrep)
		return made({ "--files-with-matches" }, {})
	end
	function command.line_number()
		--: returns(OfSlGrep)
		return made({ "--line-number" }, {})
	end
	function command.invert_match()
		--: returns(OfSlGrep)
		return made({ "--invert-match" }, {})
	end
	function command.word_regexp()
		--: returns(OfSlGrep)
		return made({ "--word-regexp" }, {})
	end
	function command.extended_regexp()
		--: returns(OfSlGrep)
		return made({ "--extended-regexp" }, {})
	end
	function command.fixed_strings()
		--: returns(OfSlGrep)
		return made({ "--fixed-strings" }, {})
	end
	function command.perl_regexp()
		--: returns(OfSlGrep)
		return made({ "--perl-regexp" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlGrep)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlGrep)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.grep = command
end

--: OfSlHeads = { is = "sl heads", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlHeads, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlHeads)
		return { is = "sl heads", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlHeads))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "heads" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlHeads)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlHeads)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlHeads)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlHeads)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfSlHeads)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.heads = command
end

--: OfSlHide = { is = "sl hide", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlHide, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlHide)
		return { is = "sl hide", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlHide))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "hide" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlHide)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlHide)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlHide)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlHide)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.cleanup()
		--: returns(OfSlHide)
		return made({ "--cleanup" }, {})
	end
	function command.bookmark(value)
		--: is(value, String)
		--: returns(OfSlHide)
		return made({ "--bookmark", words.checked_text(value) }, {  })
	end
	M.hide = command
end

--: OfSlHint = { is = "sl hint", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlHint, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlHint)
		return { is = "sl hint", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlHint))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "hint" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlHint)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlHint)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlHint)
		return made({ words.checked_text(value) }, {})
	end
	function command.ack()
		--: returns(OfSlHint)
		return made({ "--ack" }, {})
	end
	M.hint = command
end

--: OfSlHistedit = { is = "sl histedit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlHistedit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlHistedit)
		return { is = "sl histedit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlHistedit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "histedit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlHistedit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlHistedit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlHistedit)
		return made({ words.checked_text(value) }, {})
	end
	function command.commands(value)
		--: is(value, Place)
		--: returns(OfSlHistedit)
		return made({ "--commands", value.path }, { value })
	end
	function command.continue()
		--: returns(OfSlHistedit)
		return made({ "--continue" }, {})
	end
	function command.edit_plan()
		--: returns(OfSlHistedit)
		return made({ "--edit-plan" }, {})
	end
	function command.keep()
		--: returns(OfSlHistedit)
		return made({ "--keep" }, {})
	end
	function command.abort()
		--: returns(OfSlHistedit)
		return made({ "--abort" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlHistedit)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.retry()
		--: returns(OfSlHistedit)
		return made({ "--retry" }, {})
	end
	function command.show_plan()
		--: returns(OfSlHistedit)
		return made({ "--show-plan" }, {})
	end
	M.histedit = command
end

--: OfSlHistgrep = { is = "sl histgrep", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlHistgrep, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlHistgrep)
		return { is = "sl histgrep", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlHistgrep))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "histgrep" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlHistgrep)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlHistgrep)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlHistgrep)
		return made({ words.checked_text(value) }, {})
	end
	function command.print0()
		--: returns(OfSlHistgrep)
		return made({ "--print0" }, {})
	end
	function command.all()
		--: returns(OfSlHistgrep)
		return made({ "--all" }, {})
	end
	function command.text_()
		--: returns(OfSlHistgrep)
		return made({ "--text" }, {})
	end
	function command.follow()
		--: returns(OfSlHistgrep)
		return made({ "--follow" }, {})
	end
	function command.ignore_case()
		--: returns(OfSlHistgrep)
		return made({ "--ignore-case" }, {})
	end
	function command.files_with_matches()
		--: returns(OfSlHistgrep)
		return made({ "--files-with-matches" }, {})
	end
	function command.line_number()
		--: returns(OfSlHistgrep)
		return made({ "--line-number" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlHistgrep)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.user()
		--: returns(OfSlHistgrep)
		return made({ "--user" }, {})
	end
	function command.date()
		--: returns(OfSlHistgrep)
		return made({ "--date" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlHistgrep)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlHistgrep)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.histgrep = command
end

--: OfSlIdentify = { is = "sl identify", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlIdentify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlIdentify)
		return { is = "sl identify", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlIdentify))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "identify" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlIdentify)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlIdentify)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlIdentify)
		return made({ words.checked_text(value) }, {})
	end
	function command.b()
		--: returns(OfSlIdentify)
		return made({ "-b" }, {})
	end
	function command.t()
		--: returns(OfSlIdentify)
		return made({ "-t" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlIdentify)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.num()
		--: returns(OfSlIdentify)
		return made({ "--num" }, {})
	end
	function command.id()
		--: returns(OfSlIdentify)
		return made({ "--id" }, {})
	end
	function command.bookmarks()
		--: returns(OfSlIdentify)
		return made({ "--bookmarks" }, {})
	end
	M.identify = command
end

--: OfSlImport = { is = "sl import", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlImport)
		return { is = "sl import", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlImport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "import" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlImport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlImport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlImport)
		return made({ words.checked_text(value) }, {})
	end
	function command.strip(value)
		--: is(value, Number)
		--: returns(OfSlImport)
		return made({ "--strip", words.text_from_number(value) }, {  })
	end
	function command.edit()
		--: returns(OfSlImport)
		return made({ "--edit" }, {})
	end
	function command.no_commit()
		--: returns(OfSlImport)
		return made({ "--no-commit" }, {})
	end
	function command.bypass()
		--: returns(OfSlImport)
		return made({ "--bypass" }, {})
	end
	function command.partial()
		--: returns(OfSlImport)
		return made({ "--partial" }, {})
	end
	function command.exact()
		--: returns(OfSlImport)
		return made({ "--exact" }, {})
	end
	function command.prefix(value)
		--: is(value, Place)
		--: returns(OfSlImport)
		return made({ "--prefix", value.path }, { value })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSlImport)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfSlImport)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlImport)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfSlImport)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.similarity(value)
		--: is(value, String)
		--: returns(OfSlImport)
		return made({ "--similarity", words.checked_text(value) }, {  })
	end
	M.import = command
end

--: OfSlInit = { is = "sl init", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlInit)
		return { is = "sl init", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlInit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "init" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlInit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlInit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlInit)
		return made({ words.checked_text(value) }, {})
	end
	M.init = command
end

--: OfSlJournal = { is = "sl journal", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlJournal, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlJournal)
		return { is = "sl journal", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlJournal))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "journal" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlJournal)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlJournal)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlJournal)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfSlJournal)
		return made({ "--all" }, {})
	end
	function command.commits()
		--: returns(OfSlJournal)
		return made({ "--commits" }, {})
	end
	function command.patch()
		--: returns(OfSlJournal)
		return made({ "--patch" }, {})
	end
	function command.git()
		--: returns(OfSlJournal)
		return made({ "--git" }, {})
	end
	function command.limit(value)
		--: is(value, Number)
		--: returns(OfSlJournal)
		return made({ "--limit", words.text_from_number(value) }, {  })
	end
	function command.stat()
		--: returns(OfSlJournal)
		return made({ "--stat" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfSlJournal)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.journal = command
end

--: OfSlLog = { is = "sl log", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlLog)
		return { is = "sl log", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlLog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "log" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlLog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlLog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlLog)
		return made({ words.checked_text(value) }, {})
	end
	function command.follow()
		--: returns(OfSlLog)
		return made({ "--follow" }, {})
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlLog)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.copies()
		--: returns(OfSlLog)
		return made({ "--copies" }, {})
	end
	function command.keyword(value)
		--: is(value, String)
		--: returns(OfSlLog)
		return made({ "--keyword", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlLog)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.removed()
		--: returns(OfSlLog)
		return made({ "--removed" }, {})
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfSlLog)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.prune(value)
		--: is(value, String)
		--: returns(OfSlLog)
		return made({ "--prune", words.checked_text(value) }, {  })
	end
	function command.patch()
		--: returns(OfSlLog)
		return made({ "--patch" }, {})
	end
	function command.git()
		--: returns(OfSlLog)
		return made({ "--git" }, {})
	end
	function command.limit(value)
		--: is(value, Number)
		--: returns(OfSlLog)
		return made({ "--limit", words.text_from_number(value) }, {  })
	end
	function command.no_merges()
		--: returns(OfSlLog)
		return made({ "--no-merges" }, {})
	end
	function command.stat()
		--: returns(OfSlLog)
		return made({ "--stat" }, {})
	end
	function command.graph()
		--: returns(OfSlLog)
		return made({ "--graph" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfSlLog)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlLog)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude()
		--: returns(OfSlLog)
		return made({ "--exclude" }, {})
	end
	function command.all()
		--: returns(OfSlLog)
		return made({ "--all" }, {})
	end
	function command.sparse()
		--: returns(OfSlLog)
		return made({ "--sparse" }, {})
	end
	function command.remote()
		--: returns(OfSlLog)
		return made({ "--remote" }, {})
	end
	M.log = command
end

--: OfSlMerge = { is = "sl merge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlMerge)
		return { is = "sl merge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlMerge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "merge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlMerge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlMerge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlMerge)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlMerge)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.preview()
		--: returns(OfSlMerge)
		return made({ "--preview" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfSlMerge)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	M.merge = command
end

--: OfSlMetaedit = { is = "sl metaedit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlMetaedit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlMetaedit)
		return { is = "sl metaedit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlMetaedit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "metaedit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlMetaedit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlMetaedit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlMetaedit)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlMetaedit)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.fold()
		--: returns(OfSlMetaedit)
		return made({ "--fold" }, {})
	end
	function command.batch()
		--: returns(OfSlMetaedit)
		return made({ "--batch" }, {})
	end
	function command.json_input_file(value)
		--: is(value, String)
		--: returns(OfSlMetaedit)
		return made({ "--json-input-file", words.checked_text(value) }, {  })
	end
	function command.reuse_message(value)
		--: is(value, String)
		--: returns(OfSlMetaedit)
		return made({ "--reuse-message", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSlMetaedit)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfSlMetaedit)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlMetaedit)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfSlMetaedit)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	M.metaedit = command
end

--: OfSlNext = { is = "sl next", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlNext, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlNext)
		return { is = "sl next", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlNext))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "next" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlNext)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlNext)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlNext)
		return made({ words.checked_text(value) }, {})
	end
	function command.newest()
		--: returns(OfSlNext)
		return made({ "--newest" }, {})
	end
	function command.rebase()
		--: returns(OfSlNext)
		return made({ "--rebase" }, {})
	end
	function command.top()
		--: returns(OfSlNext)
		return made({ "--top" }, {})
	end
	function command.bookmark()
		--: returns(OfSlNext)
		return made({ "--bookmark" }, {})
	end
	function command.no_activate_bookmark()
		--: returns(OfSlNext)
		return made({ "--no-activate-bookmark" }, {})
	end
	function command.towards(value)
		--: is(value, String)
		--: returns(OfSlNext)
		return made({ "--towards", words.checked_text(value) }, {  })
	end
	function command.clean()
		--: returns(OfSlNext)
		return made({ "--clean" }, {})
	end
	function command.move_bookmark()
		--: returns(OfSlNext)
		return made({ "--move-bookmark" }, {})
	end
	function command.merge()
		--: returns(OfSlNext)
		return made({ "--merge" }, {})
	end
	function command.check()
		--: returns(OfSlNext)
		return made({ "--check" }, {})
	end
	M.next = command
end

--: OfSlPaths = { is = "sl paths", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlPaths, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlPaths)
		return { is = "sl paths", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlPaths))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "paths" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlPaths)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlPaths)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlPaths)
		return made({ words.checked_text(value) }, {})
	end
	function command.delete(value)
		--: is(value, String)
		--: returns(OfSlPaths)
		return made({ "--delete", words.checked_text(value) }, {  })
	end
	function command.add(value, value_2)
		--: is(value, String); is(value_2, Place)
		--: returns(OfSlPaths)
		return made({ "--add", words.checked_text(value), value_2.path }, { value_2 })
	end
	M.paths = command
end

--: OfSlPhase = { is = "sl phase", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlPhase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlPhase)
		return { is = "sl phase", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlPhase))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "phase" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlPhase)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlPhase)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlPhase)
		return made({ words.checked_text(value) }, {})
	end
	function command.public()
		--: returns(OfSlPhase)
		return made({ "--public" }, {})
	end
	function command.draft()
		--: returns(OfSlPhase)
		return made({ "--draft" }, {})
	end
	function command.secret()
		--: returns(OfSlPhase)
		return made({ "--secret" }, {})
	end
	function command.force()
		--: returns(OfSlPhase)
		return made({ "--force" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlPhase)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	M.phase = command
end

--: OfSlPrefetch = { is = "sl prefetch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlPrefetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlPrefetch)
		return { is = "sl prefetch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlPrefetch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "prefetch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlPrefetch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlPrefetch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlPrefetch)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlPrefetch)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.base(value)
		--: is(value, String)
		--: returns(OfSlPrefetch)
		return made({ "--base", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlPrefetch)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlPrefetch)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.prefetch = command
end

--: OfSlPrevious = { is = "sl previous", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlPrevious, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlPrevious)
		return { is = "sl previous", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlPrevious))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "previous" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlPrevious)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlPrevious)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlPrevious)
		return made({ words.checked_text(value) }, {})
	end
	function command.newest()
		--: returns(OfSlPrevious)
		return made({ "--newest" }, {})
	end
	function command.bottom()
		--: returns(OfSlPrevious)
		return made({ "--bottom" }, {})
	end
	function command.bookmark()
		--: returns(OfSlPrevious)
		return made({ "--bookmark" }, {})
	end
	function command.no_activate_bookmark()
		--: returns(OfSlPrevious)
		return made({ "--no-activate-bookmark" }, {})
	end
	function command.clean()
		--: returns(OfSlPrevious)
		return made({ "--clean" }, {})
	end
	function command.move_bookmark()
		--: returns(OfSlPrevious)
		return made({ "--move-bookmark" }, {})
	end
	function command.merge()
		--: returns(OfSlPrevious)
		return made({ "--merge" }, {})
	end
	function command.check()
		--: returns(OfSlPrevious)
		return made({ "--check" }, {})
	end
	M.previous = command
end

--: OfSlPull = { is = "sl pull", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlPull)
		return { is = "sl pull", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlPull))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "pull" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlPull)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlPull)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlPull)
		return made({ words.checked_text(value) }, {})
	end
	function command.update()
		--: returns(OfSlPull)
		return made({ "--update" }, {})
	end
	function command.force()
		--: returns(OfSlPull)
		return made({ "--force" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlPull)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.bookmark()
		--: returns(OfSlPull)
		return made({ "--bookmark" }, {})
	end
	function command.rebase()
		--: returns(OfSlPull)
		return made({ "--rebase" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfSlPull)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.dest(value)
		--: is(value, String)
		--: returns(OfSlPull)
		return made({ "--dest", words.checked_text(value) }, {  })
	end
	M.pull = command
end

--: OfSlPurge = { is = "sl purge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlPurge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlPurge)
		return { is = "sl purge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlPurge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "purge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlPurge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlPurge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlPurge)
		return made({ words.checked_text(value) }, {})
	end
	function command.abort_on_err()
		--: returns(OfSlPurge)
		return made({ "--abort-on-err" }, {})
	end
	function command.ignored()
		--: returns(OfSlPurge)
		return made({ "--ignored" }, {})
	end
	function command.dirs()
		--: returns(OfSlPurge)
		return made({ "--dirs" }, {})
	end
	function command.files()
		--: returns(OfSlPurge)
		return made({ "--files" }, {})
	end
	function command.print()
		--: returns(OfSlPurge)
		return made({ "--print" }, {})
	end
	function command.print0()
		--: returns(OfSlPurge)
		return made({ "--print0" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlPurge)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlPurge)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.purge = command
end

--: OfSlPush = { is = "sl push", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlPush)
		return { is = "sl push", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlPush))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "push" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlPush)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlPush)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlPush)
		return made({ words.checked_text(value) }, {})
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfSlPush)
		return made({ "--to", words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfSlPush)
		return made({ "--force" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlPush)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.to_(value)
		--: is(value, String)
		--: returns(OfSlPush)
		return made({ "--to", words.checked_text(value) }, {  })
	end
	function command.delete(value)
		--: is(value, String)
		--: returns(OfSlPush)
		return made({ "--delete", words.checked_text(value) }, {  })
	end
	function command.create()
		--: returns(OfSlPush)
		return made({ "--create" }, {})
	end
	M.push = command
end

--: OfSlRebase = { is = "sl rebase", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlRebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlRebase)
		return { is = "sl rebase", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlRebase))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "rebase" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlRebase)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlRebase)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlRebase)
		return made({ words.checked_text(value) }, {})
	end
	function command.source(value)
		--: is(value, String)
		--: returns(OfSlRebase)
		return made({ "--source", words.checked_text(value) }, {  })
	end
	function command.base(value)
		--: is(value, String)
		--: returns(OfSlRebase)
		return made({ "--base", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlRebase)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.dest()
		--: returns(OfSlRebase)
		return made({ "--dest" }, {})
	end
	function command.collapse()
		--: returns(OfSlRebase)
		return made({ "--collapse" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSlRebase)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.edit()
		--: returns(OfSlRebase)
		return made({ "--edit" }, {})
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfSlRebase)
		return made({ "--logfile", value.path }, { value })
	end
	function command.keep()
		--: returns(OfSlRebase)
		return made({ "--keep" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfSlRebase)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.continue()
		--: returns(OfSlRebase)
		return made({ "--continue" }, {})
	end
	function command.abort()
		--: returns(OfSlRebase)
		return made({ "--abort" }, {})
	end
	function command.quit()
		--: returns(OfSlRebase)
		return made({ "--quit" }, {})
	end
	function command.restack()
		--: returns(OfSlRebase)
		return made({ "--restack" }, {})
	end
	function command.interactive()
		--: returns(OfSlRebase)
		return made({ "--interactive" }, {})
	end
	M.rebase = command
end

--: OfSlRecord = { is = "sl record", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlRecord, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlRecord)
		return { is = "sl record", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlRecord))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "record" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlRecord)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlRecord)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlRecord)
		return made({ words.checked_text(value) }, {})
	end
	function command.addremove()
		--: returns(OfSlRecord)
		return made({ "--addremove" }, {})
	end
	function command.amend()
		--: returns(OfSlRecord)
		return made({ "--amend" }, {})
	end
	function command.secret()
		--: returns(OfSlRecord)
		return made({ "--secret" }, {})
	end
	function command.edit()
		--: returns(OfSlRecord)
		return made({ "--edit" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSlRecord)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfSlRecord)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlRecord)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfSlRecord)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfSlRecord)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfSlRecord)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfSlRecord)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfSlRecord)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlRecord)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlRecord)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.record = command
end

--: OfSlRedo = { is = "sl redo", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlRedo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlRedo)
		return { is = "sl redo", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlRedo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "redo" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlRedo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlRedo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlRedo)
		return made({ words.checked_text(value) }, {})
	end
	function command.preview()
		--: returns(OfSlRedo)
		return made({ "--preview" }, {})
	end
	M.redo = command
end

--: OfSlRemove = { is = "sl remove", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlRemove)
		return { is = "sl remove", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlRemove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "remove" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlRemove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlRemove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlRemove)
		return made({ words.checked_text(value) }, {})
	end
	function command.mark()
		--: returns(OfSlRemove)
		return made({ "--mark" }, {})
	end
	function command.force()
		--: returns(OfSlRemove)
		return made({ "--force" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlRemove)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlRemove)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.remove = command
end

--: OfSlRename = { is = "sl rename", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlRename)
		return { is = "sl rename", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlRename))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "rename" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlRename)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlRename)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlRename)
		return made({ words.checked_text(value) }, {})
	end
	function command.mark()
		--: returns(OfSlRename)
		return made({ "--mark" }, {})
	end
	function command.amend()
		--: returns(OfSlRename)
		return made({ "--amend" }, {})
	end
	function command.force()
		--: returns(OfSlRename)
		return made({ "--force" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlRename)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlRename)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfSlRename)
		return made({ "--dry-run" }, {})
	end
	M.rename = command
end

--: OfSlResolve = { is = "sl resolve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlResolve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlResolve)
		return { is = "sl resolve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlResolve))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "resolve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlResolve)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlResolve)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlResolve)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfSlResolve)
		return made({ "--all" }, {})
	end
	function command.list()
		--: returns(OfSlResolve)
		return made({ "--list" }, {})
	end
	function command.mark()
		--: returns(OfSlResolve)
		return made({ "--mark" }, {})
	end
	function command.unmark()
		--: returns(OfSlResolve)
		return made({ "--unmark" }, {})
	end
	function command.no_status()
		--: returns(OfSlResolve)
		return made({ "--no-status" }, {})
	end
	function command.root_relative()
		--: returns(OfSlResolve)
		return made({ "--root-relative" }, {})
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfSlResolve)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlResolve)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude()
		--: returns(OfSlResolve)
		return made({ "--exclude" }, {})
	end
	function command.skip()
		--: returns(OfSlResolve)
		return made({ "--skip" }, {})
	end
	M.resolve = command
end

--: OfSlRevert = { is = "sl revert", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlRevert)
		return { is = "sl revert", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlRevert))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "revert" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlRevert)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlRevert)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlRevert)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfSlRevert)
		return made({ "--all" }, {})
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlRevert)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlRevert)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.no_backup()
		--: returns(OfSlRevert)
		return made({ "--no-backup" }, {})
	end
	function command.interactive()
		--: returns(OfSlRevert)
		return made({ "--interactive" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlRevert)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlRevert)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfSlRevert)
		return made({ "--dry-run" }, {})
	end
	M.revert = command
end

--: OfSlRevisions = { is = "sl revisions", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlRevisions, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlRevisions)
		return { is = "sl revisions", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlRevisions))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "revisions" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlRevisions)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlRevisions)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlRevisions)
		return made({ words.checked_text(value) }, {})
	end
	function command.f()
		--: returns(OfSlRevisions)
		return made({ "-f" }, {})
	end
	function command.d(value)
		--: is(value, String)
		--: returns(OfSlRevisions)
		return made({ "-d", words.checked_text(value) }, {  })
	end
	function command.k(value)
		--: is(value, String)
		--: returns(OfSlRevisions)
		return made({ "-k", words.checked_text(value) }, {  })
	end
	function command.m()
		--: returns(OfSlRevisions)
		return made({ "-m" }, {})
	end
	function command.u(value)
		--: is(value, String)
		--: returns(OfSlRevisions)
		return made({ "-u", words.checked_text(value) }, {  })
	end
	function command.b(value)
		--: is(value, String)
		--: returns(OfSlRevisions)
		return made({ "-b", words.checked_text(value) }, {  })
	end
	function command.P(value)
		--: is(value, String)
		--: returns(OfSlRevisions)
		return made({ "-P", words.checked_text(value) }, {  })
	end
	function command.l(value)
		--: is(value, String)
		--: returns(OfSlRevisions)
		return made({ "-l", words.checked_text(value) }, {  })
	end
	M.revisions = command
end

--: OfSlRoot = { is = "sl root", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlRoot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlRoot)
		return { is = "sl root", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlRoot))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "root" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlRoot)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlRoot)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlRoot)
		return made({ words.checked_text(value) }, {})
	end
	function command.shared()
		--: returns(OfSlRoot)
		return made({ "--shared" }, {})
	end
	M.root = command
end

--: OfSlServe = { is = "sl serve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlServe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlServe)
		return { is = "sl serve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlServe))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "serve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlServe)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlServe)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlServe)
		return made({ words.checked_text(value) }, {})
	end
	function command.accesslog(value)
		--: is(value, Place)
		--: returns(OfSlServe)
		return made({ "--accesslog", value.path }, { value })
	end
	function command.daemon()
		--: returns(OfSlServe)
		return made({ "--daemon" }, {})
	end
	function command.daemon_postexec(value)
		--: is(value, String)
		--: returns(OfSlServe)
		return made({ "--daemon-postexec", words.checked_text(value) }, {  })
	end
	function command.errorlog(value)
		--: is(value, Place)
		--: returns(OfSlServe)
		return made({ "--errorlog", value.path }, { value })
	end
	function command.port(value)
		--: is(value, String)
		--: returns(OfSlServe)
		return made({ "--port", words.checked_text(value) }, {  })
	end
	function command.address(value)
		--: is(value, String)
		--: returns(OfSlServe)
		return made({ "--address", words.checked_text(value) }, {  })
	end
	function command.prefix(value)
		--: is(value, String)
		--: returns(OfSlServe)
		return made({ "--prefix", words.checked_text(value) }, {  })
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfSlServe)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.pid_file(value)
		--: is(value, Place)
		--: returns(OfSlServe)
		return made({ "--pid-file", value.path }, { value })
	end
	function command.port_file(value)
		--: is(value, Place)
		--: returns(OfSlServe)
		return made({ "--port-file", value.path }, { value })
	end
	function command.templates(value)
		--: is(value, String)
		--: returns(OfSlServe)
		return made({ "--templates", words.checked_text(value) }, {  })
	end
	function command.style(value)
		--: is(value, String)
		--: returns(OfSlServe)
		return made({ "--style", words.checked_text(value) }, {  })
	end
	function command.ipv6()
		--: returns(OfSlServe)
		return made({ "--ipv6" }, {})
	end
	function command.certificate(value)
		--: is(value, Place)
		--: returns(OfSlServe)
		return made({ "--certificate", value.path }, { value })
	end
	M.serve = command
end

--: OfSlShelve = { is = "sl shelve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlShelve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlShelve)
		return { is = "sl shelve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlShelve))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "shelve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlShelve)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlShelve)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlShelve)
		return made({ words.checked_text(value) }, {})
	end
	function command.addremove()
		--: returns(OfSlShelve)
		return made({ "--addremove" }, {})
	end
	function command.unknown()
		--: returns(OfSlShelve)
		return made({ "--unknown" }, {})
	end
	function command.cleanup()
		--: returns(OfSlShelve)
		return made({ "--cleanup" }, {})
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlShelve)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.delete()
		--: returns(OfSlShelve)
		return made({ "--delete" }, {})
	end
	function command.edit()
		--: returns(OfSlShelve)
		return made({ "--edit" }, {})
	end
	function command.list()
		--: returns(OfSlShelve)
		return made({ "--list" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSlShelve)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfSlShelve)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.patch()
		--: returns(OfSlShelve)
		return made({ "--patch" }, {})
	end
	function command.interactive()
		--: returns(OfSlShelve)
		return made({ "--interactive" }, {})
	end
	function command.stat()
		--: returns(OfSlShelve)
		return made({ "--stat" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlShelve)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlShelve)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.shelve = command
end

--: OfSlShow = { is = "sl show", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlShow)
		return { is = "sl show", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlShow))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "show" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlShow)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlShow)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlShow)
		return made({ words.checked_text(value) }, {})
	end
	function command.nodates()
		--: returns(OfSlShow)
		return made({ "--nodates" }, {})
	end
	function command.noprefix()
		--: returns(OfSlShow)
		return made({ "--noprefix" }, {})
	end
	function command.stat()
		--: returns(OfSlShow)
		return made({ "--stat" }, {})
	end
	function command.git()
		--: returns(OfSlShow)
		return made({ "--git" }, {})
	end
	function command.unified(value)
		--: is(value, String)
		--: returns(OfSlShow)
		return made({ "--unified", words.checked_text(value) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfSlShow)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfSlShow)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfSlShow)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfSlShow)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfSlShow)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlShow)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlShow)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.show = command
end

--: OfSlSmartlog = { is = "sl smartlog", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSmartlog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSmartlog)
		return { is = "sl smartlog", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSmartlog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "smartlog" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSmartlog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSmartlog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSmartlog)
		return made({ words.checked_text(value) }, {})
	end
	function command.master(value)
		--: is(value, String)
		--: returns(OfSlSmartlog)
		return made({ "--master", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlSmartlog)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfSlSmartlog)
		return made({ "--all" }, {})
	end
	function command.commit_info()
		--: returns(OfSlSmartlog)
		return made({ "--commit-info" }, {})
	end
	function command.patch()
		--: returns(OfSlSmartlog)
		return made({ "--patch" }, {})
	end
	function command.git()
		--: returns(OfSlSmartlog)
		return made({ "--git" }, {})
	end
	function command.no_merges()
		--: returns(OfSlSmartlog)
		return made({ "--no-merges" }, {})
	end
	function command.stat()
		--: returns(OfSlSmartlog)
		return made({ "--stat" }, {})
	end
	function command.graph()
		--: returns(OfSlSmartlog)
		return made({ "--graph" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfSlSmartlog)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.smartlog = command
end

--: OfSlSparse = { is = "sl sparse", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparse, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparse)
		return { is = "sl sparse", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparse))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparse)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparse)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparse)
		return made({ words.checked_text(value) }, {})
	end
	M.sparse = command
end

--: OfSlSparseClear = { is = "sl sparse clear", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseClear, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseClear)
		return { is = "sl sparse clear", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseClear))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "clear" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseClear)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseClear)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseClear)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfSlSparseClear)
		return made({ "--force" }, {})
	end
	M.sparse_clear = command
end

--: OfSlSparseDisable = { is = "sl sparse disable", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseDisable, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseDisable)
		return { is = "sl sparse disable", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseDisable))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "disable" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseDisable)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseDisable)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseDisable)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfSlSparseDisable)
		return made({ "--force" }, {})
	end
	M.sparse_disable = command
end

--: OfSlSparseEnable = { is = "sl sparse enable", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseEnable, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseEnable)
		return { is = "sl sparse enable", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseEnable))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "enable" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseEnable)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseEnable)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseEnable)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfSlSparseEnable)
		return made({ "--force" }, {})
	end
	M.sparse_enable = command
end

--: OfSlSparseExclude = { is = "sl sparse exclude", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseExclude, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseExclude)
		return { is = "sl sparse exclude", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseExclude))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "exclude" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseExclude)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseExclude)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseExclude)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfSlSparseExclude)
		return made({ "--force" }, {})
	end
	M.sparse_exclude = command
end

--: OfSlSparseExplain = { is = "sl sparse explain", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseExplain, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseExplain)
		return { is = "sl sparse explain", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseExplain))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "explain" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseExplain)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseExplain)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseExplain)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlSparseExplain)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfSlSparseExplain)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.sparse_explain = command
end

--: OfSlSparseFiles = { is = "sl sparse files", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseFiles)
		return { is = "sl sparse files", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseFiles))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "files" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseFiles)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseFiles)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseFiles)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlSparseFiles)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfSlSparseFiles)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.sparse_files = command
end

--: OfSlSparseImportrules = { is = "sl sparse importrules", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseImportrules, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseImportrules)
		return { is = "sl sparse importrules", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseImportrules))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "importrules" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseImportrules)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseImportrules)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseImportrules)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfSlSparseImportrules)
		return made({ "--force" }, {})
	end
	M.sparse_importrules = command
end

--: OfSlSparseInclude = { is = "sl sparse include", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseInclude, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseInclude)
		return { is = "sl sparse include", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseInclude))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "include" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseInclude)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseInclude)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseInclude)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfSlSparseInclude)
		return made({ "--force" }, {})
	end
	M.sparse_include = command
end

--: OfSlSparseList = { is = "sl sparse list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseList)
		return { is = "sl sparse list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseList)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlSparseList)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.with_field(value)
		--: is(value, String)
		--: returns(OfSlSparseList)
		return made({ "--with-field", words.checked_text(value) }, {  })
	end
	function command.without_field()
		--: returns(OfSlSparseList)
		return made({ "--without-field" }, {})
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfSlSparseList)
		return made({ "--filter", words.checked_text(value) }, {  })
	end
	function command.contains_file(value)
		--: is(value, Place)
		--: returns(OfSlSparseList)
		return made({ "--contains-file", value.path }, { value })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfSlSparseList)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.sparse_list = command
end

--: OfSlSparseMake = { is = "sl sparse make", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseMake, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseMake)
		return { is = "sl sparse make", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseMake))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "make" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseMake)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseMake)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseMake)
		return made({ words.checked_text(value) }, {})
	end
	M.sparse_make = command
end

--: OfSlSparseRefresh = { is = "sl sparse refresh", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseRefresh, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseRefresh)
		return { is = "sl sparse refresh", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseRefresh))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "refresh" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseRefresh)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseRefresh)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseRefresh)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfSlSparseRefresh)
		return made({ "--force" }, {})
	end
	M.sparse_refresh = command
end

--: OfSlSparseReset = { is = "sl sparse reset", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseReset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseReset)
		return { is = "sl sparse reset", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseReset))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "reset" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseReset)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseReset)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseReset)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfSlSparseReset)
		return made({ "--force" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfSlSparseReset)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.sparse_reset = command
end

--: OfSlSparseShow = { is = "sl sparse show", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseShow)
		return { is = "sl sparse show", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseShow))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "show" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseShow)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseShow)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseShow)
		return made({ words.checked_text(value) }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfSlSparseShow)
		return made({ "--template", words.checked_text(value) }, {  })
	end
	M.sparse_show = command
end

--: OfSlSparseSwitch = { is = "sl sparse switch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseSwitch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseSwitch)
		return { is = "sl sparse switch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseSwitch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "switch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseSwitch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseSwitch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseSwitch)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfSlSparseSwitch)
		return made({ "--force" }, {})
	end
	M.sparse_switch = command
end

--: OfSlSparseUnexclude = { is = "sl sparse unexclude", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseUnexclude, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseUnexclude)
		return { is = "sl sparse unexclude", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseUnexclude))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "unexclude" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseUnexclude)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseUnexclude)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseUnexclude)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfSlSparseUnexclude)
		return made({ "--force" }, {})
	end
	M.sparse_unexclude = command
end

--: OfSlSparseUninclude = { is = "sl sparse uninclude", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSparseUninclude, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSparseUninclude)
		return { is = "sl sparse uninclude", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSparseUninclude))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "sparse", "uninclude" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSparseUninclude)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSparseUninclude)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSparseUninclude)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfSlSparseUninclude)
		return made({ "--force" }, {})
	end
	M.sparse_uninclude = command
end

--: OfSlSplit = { is = "sl split", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSplit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSplit)
		return { is = "sl split", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSplit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "split" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSplit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSplit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSplit)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value, value_2, value_3, value_4)
		--: is(value, String); is(value_2, String); is(value_3, String); is(value_4, String)
		--: returns(OfSlSplit)
		return made({ "--rev", words.checked_text(value), words.checked_text(value_2), words.checked_text(value_3), words.checked_text(value_4) }, {  })
	end
	function command.no_rebase()
		--: returns(OfSlSplit)
		return made({ "--no-rebase" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSlSplit)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfSlSplit)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlSplit)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfSlSplit)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	M.split = command
end

--: OfSlStatus = { is = "sl status", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlStatus)
		return { is = "sl status", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlStatus))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "status" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlStatus)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlStatus)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlStatus)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfSlStatus)
		return made({ "--all" }, {})
	end
	function command.modified()
		--: returns(OfSlStatus)
		return made({ "--modified" }, {})
	end
	function command.added()
		--: returns(OfSlStatus)
		return made({ "--added" }, {})
	end
	function command.removed()
		--: returns(OfSlStatus)
		return made({ "--removed" }, {})
	end
	function command.deleted()
		--: returns(OfSlStatus)
		return made({ "--deleted" }, {})
	end
	function command.clean()
		--: returns(OfSlStatus)
		return made({ "--clean" }, {})
	end
	function command.unknown()
		--: returns(OfSlStatus)
		return made({ "--unknown" }, {})
	end
	function command.ignored()
		--: returns(OfSlStatus)
		return made({ "--ignored" }, {})
	end
	function command.no_status()
		--: returns(OfSlStatus)
		return made({ "--no-status" }, {})
	end
	function command.copies()
		--: returns(OfSlStatus)
		return made({ "--copies" }, {})
	end
	function command.print0()
		--: returns(OfSlStatus)
		return made({ "--print0" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlStatus)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfSlStatus)
		return made({ "--change", words.checked_text(value) }, {  })
	end
	function command.root_relative()
		--: returns(OfSlStatus)
		return made({ "--root-relative" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlStatus)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlStatus)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.status = command
end

--: OfSlSubtree = { is = "sl subtree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSubtree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSubtree)
		return { is = "sl subtree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSubtree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "subtree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSubtree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSubtree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSubtree)
		return made({ words.checked_text(value) }, {})
	end
	M.subtree = command
end

--: OfSlSubtreeDiff = { is = "sl subtree diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSubtreeDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSubtreeDiff)
		return { is = "sl subtree diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSubtreeDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "subtree", "diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSubtreeDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSubtreeDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSubtreeDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlSubtreeDiff)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.text_()
		--: returns(OfSlSubtreeDiff)
		return made({ "--text" }, {})
	end
	function command.git()
		--: returns(OfSlSubtreeDiff)
		return made({ "--git" }, {})
	end
	function command.binary()
		--: returns(OfSlSubtreeDiff)
		return made({ "--binary" }, {})
	end
	function command.nodates()
		--: returns(OfSlSubtreeDiff)
		return made({ "--nodates" }, {})
	end
	function command.noprefix()
		--: returns(OfSlSubtreeDiff)
		return made({ "--noprefix" }, {})
	end
	function command.show_function()
		--: returns(OfSlSubtreeDiff)
		return made({ "--show-function" }, {})
	end
	function command.reverse()
		--: returns(OfSlSubtreeDiff)
		return made({ "--reverse" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfSlSubtreeDiff)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_space_change()
		--: returns(OfSlSubtreeDiff)
		return made({ "--ignore-space-change" }, {})
	end
	function command.ignore_blank_lines()
		--: returns(OfSlSubtreeDiff)
		return made({ "--ignore-blank-lines" }, {})
	end
	function command.ignore_space_at_eol()
		--: returns(OfSlSubtreeDiff)
		return made({ "--ignore-space-at-eol" }, {})
	end
	function command.unified(value)
		--: is(value, Number)
		--: returns(OfSlSubtreeDiff)
		return made({ "--unified", words.text_from_number(value) }, {  })
	end
	function command.stat()
		--: returns(OfSlSubtreeDiff)
		return made({ "--stat" }, {})
	end
	function command.root(value)
		--: is(value, Place)
		--: returns(OfSlSubtreeDiff)
		return made({ "--root", value.path }, { value })
	end
	function command.only_files_in_revs()
		--: returns(OfSlSubtreeDiff)
		return made({ "--only-files-in-revs" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlSubtreeDiff)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude()
		--: returns(OfSlSubtreeDiff)
		return made({ "--exclude" }, {})
	end
	function command.from_path(value)
		--: is(value, Place)
		--: returns(OfSlSubtreeDiff)
		return made({ "--from-path", value.path }, { value })
	end
	function command.to_path(value)
		--: is(value, Place)
		--: returns(OfSlSubtreeDiff)
		return made({ "--to-path", value.path }, { value })
	end
	M.subtree_diff = command
end

--: OfSlSubtreeGraft = { is = "sl subtree graft", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSubtreeGraft, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSubtreeGraft)
		return { is = "sl subtree graft", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSubtreeGraft))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "subtree", "graft" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSubtreeGraft)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSubtreeGraft)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSubtreeGraft)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlSubtreeGraft)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.continue()
		--: returns(OfSlSubtreeGraft)
		return made({ "--continue" }, {})
	end
	function command.abort()
		--: returns(OfSlSubtreeGraft)
		return made({ "--abort" }, {})
	end
	function command.edit()
		--: returns(OfSlSubtreeGraft)
		return made({ "--edit" }, {})
	end
	function command.log()
		--: returns(OfSlSubtreeGraft)
		return made({ "--log" }, {})
	end
	function command.force()
		--: returns(OfSlSubtreeGraft)
		return made({ "--force" }, {})
	end
	function command.currentdate()
		--: returns(OfSlSubtreeGraft)
		return made({ "--currentdate" }, {})
	end
	function command.currentuser()
		--: returns(OfSlSubtreeGraft)
		return made({ "--currentuser" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSlSubtreeGraft)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfSlSubtreeGraft)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlSubtreeGraft)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfSlSubtreeGraft)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfSlSubtreeGraft)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfSlSubtreeGraft)
		return made({ "--dry-run" }, {})
	end
	function command.from_path(value)
		--: is(value, Place)
		--: returns(OfSlSubtreeGraft)
		return made({ "--from-path", value.path }, { value })
	end
	function command.to_path(value)
		--: is(value, Place)
		--: returns(OfSlSubtreeGraft)
		return made({ "--to-path", value.path }, { value })
	end
	M.subtree_graft = command
end

--: OfSlSubtreeImport = { is = "sl subtree import", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSubtreeImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSubtreeImport)
		return { is = "sl subtree import", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSubtreeImport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "subtree", "import" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSubtreeImport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSubtreeImport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSubtreeImport)
		return made({ words.checked_text(value) }, {})
	end
	function command.url(value)
		--: is(value, String)
		--: returns(OfSlSubtreeImport)
		return made({ "--url", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlSubtreeImport)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfSlSubtreeImport)
		return made({ "--force" }, {})
	end
	function command.from_path(value)
		--: is(value, Place)
		--: returns(OfSlSubtreeImport)
		return made({ "--from-path", value.path }, { value })
	end
	function command.to_path(value)
		--: is(value, Place)
		--: returns(OfSlSubtreeImport)
		return made({ "--to-path", value.path }, { value })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSlSubtreeImport)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfSlSubtreeImport)
		return made({ "--logfile", value.path }, { value })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlSubtreeImport)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfSlSubtreeImport)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	M.subtree_import = command
end

--: OfSlSubtreeInspect = { is = "sl subtree inspect", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSubtreeInspect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSubtreeInspect)
		return { is = "sl subtree inspect", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSubtreeInspect))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "subtree", "inspect" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSubtreeInspect)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSubtreeInspect)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSubtreeInspect)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlSubtreeInspect)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	M.subtree_inspect = command
end

--: OfSlSubtreeMerge = { is = "sl subtree merge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSubtreeMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSubtreeMerge)
		return { is = "sl subtree merge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSubtreeMerge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "subtree", "merge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSubtreeMerge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSubtreeMerge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSubtreeMerge)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlSubtreeMerge)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfSlSubtreeMerge)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	function command.from_path(value)
		--: is(value, Place)
		--: returns(OfSlSubtreeMerge)
		return made({ "--from-path", value.path }, { value })
	end
	function command.to_path(value)
		--: is(value, Place)
		--: returns(OfSlSubtreeMerge)
		return made({ "--to-path", value.path }, { value })
	end
	M.subtree_merge = command
end

--: OfSlSubtreePrefetch = { is = "sl subtree prefetch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSubtreePrefetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSubtreePrefetch)
		return { is = "sl subtree prefetch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSubtreePrefetch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "subtree", "prefetch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSubtreePrefetch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSubtreePrefetch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSubtreePrefetch)
		return made({ words.checked_text(value) }, {})
	end
	function command.url(value)
		--: is(value, String)
		--: returns(OfSlSubtreePrefetch)
		return made({ "--url", words.checked_text(value) }, {  })
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlSubtreePrefetch)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfSlSubtreePrefetch)
		return made({ "--force" }, {})
	end
	M.subtree_prefetch = command
end

--: OfSlSummary = { is = "sl summary", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlSummary, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlSummary)
		return { is = "sl summary", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlSummary))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "summary" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlSummary)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlSummary)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlSummary)
		return made({ words.checked_text(value) }, {})
	end
	function command.remote()
		--: returns(OfSlSummary)
		return made({ "--remote" }, {})
	end
	M.summary = command
end

--: OfSlTag = { is = "sl tag", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlTag)
		return { is = "sl tag", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlTag))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "tag" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlTag)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlTag)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlTag)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfSlTag)
		return made({ "--force" }, {})
	end
	function command.local_()
		--: returns(OfSlTag)
		return made({ "--local" }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlTag)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	function command.remove()
		--: returns(OfSlTag)
		return made({ "--remove" }, {})
	end
	function command.edit()
		--: returns(OfSlTag)
		return made({ "--edit" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfSlTag)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfSlTag)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.user(value)
		--: is(value, String)
		--: returns(OfSlTag)
		return made({ "--user", words.checked_text(value) }, {  })
	end
	M.tag = command
end

--: OfSlUnbundle = { is = "sl unbundle", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlUnbundle, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlUnbundle)
		return { is = "sl unbundle", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlUnbundle))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "unbundle" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlUnbundle)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlUnbundle)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlUnbundle)
		return made({ words.checked_text(value) }, {})
	end
	function command.update()
		--: returns(OfSlUnbundle)
		return made({ "--update" }, {})
	end
	M.unbundle = command
end

--: OfSlUncommit = { is = "sl uncommit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlUncommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlUncommit)
		return { is = "sl uncommit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlUncommit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "uncommit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlUncommit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlUncommit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlUncommit)
		return made({ words.checked_text(value) }, {})
	end
	function command.keep()
		--: returns(OfSlUncommit)
		return made({ "--keep" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlUncommit)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlUncommit)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	M.uncommit = command
end

--: OfSlUncopy = { is = "sl uncopy", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlUncopy, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlUncopy)
		return { is = "sl uncopy", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlUncopy))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "uncopy" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlUncopy)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlUncopy)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlUncopy)
		return made({ words.checked_text(value) }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfSlUncopy)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfSlUncopy)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfSlUncopy)
		return made({ "--dry-run" }, {})
	end
	M.uncopy = command
end

--: OfSlUndo = { is = "sl undo", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlUndo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlUndo)
		return { is = "sl undo", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlUndo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "undo" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlUndo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlUndo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlUndo)
		return made({ words.checked_text(value) }, {})
	end
	function command.absolute()
		--: returns(OfSlUndo)
		return made({ "--absolute" }, {})
	end
	function command.interactive()
		--: returns(OfSlUndo)
		return made({ "--interactive" }, {})
	end
	function command.keep()
		--: returns(OfSlUndo)
		return made({ "--keep" }, {})
	end
	function command.step(value)
		--: is(value, String)
		--: returns(OfSlUndo)
		return made({ "--step", words.checked_text(value) }, {  })
	end
	function command.preview()
		--: returns(OfSlUndo)
		return made({ "--preview" }, {})
	end
	M.undo = command
end

--: OfSlUnhide = { is = "sl unhide", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlUnhide, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlUnhide)
		return { is = "sl unhide", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlUnhide))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "unhide" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlUnhide)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlUnhide)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlUnhide)
		return made({ words.checked_text(value) }, {})
	end
	function command.rev(value)
		--: is(value, String)
		--: returns(OfSlUnhide)
		return made({ "--rev", words.checked_text(value) }, {  })
	end
	M.unhide = command
end

--: OfSlUnshelve = { is = "sl unshelve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlUnshelve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlUnshelve)
		return { is = "sl unshelve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlUnshelve))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "unshelve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlUnshelve)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlUnshelve)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlUnshelve)
		return made({ words.checked_text(value) }, {})
	end
	function command.abort()
		--: returns(OfSlUnshelve)
		return made({ "--abort" }, {})
	end
	function command.continue()
		--: returns(OfSlUnshelve)
		return made({ "--continue" }, {})
	end
	function command.keep()
		--: returns(OfSlUnshelve)
		return made({ "--keep" }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfSlUnshelve)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.tool(value)
		--: is(value, String)
		--: returns(OfSlUnshelve)
		return made({ "--tool", words.checked_text(value) }, {  })
	end
	M.unshelve = command
end

--: OfSlVerify = { is = "sl verify", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlVerify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlVerify)
		return { is = "sl verify", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlVerify))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "verify" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlVerify)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlVerify)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlVerify)
		return made({ words.checked_text(value) }, {})
	end
	function command.dag()
		--: returns(OfSlVerify)
		return made({ "--dag" }, {})
	end
	M.verify = command
end

--: OfSlVerifyremotefilelog = { is = "sl verifyremotefilelog", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlVerifyremotefilelog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlVerifyremotefilelog)
		return { is = "sl verifyremotefilelog", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlVerifyremotefilelog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "verifyremotefilelog" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlVerifyremotefilelog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlVerifyremotefilelog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlVerifyremotefilelog)
		return made({ words.checked_text(value) }, {})
	end
	function command.decompress()
		--: returns(OfSlVerifyremotefilelog)
		return made({ "--decompress" }, {})
	end
	M.verifyremotefilelog = command
end

--: OfSlWeb = { is = "sl web", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSlWeb, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSlWeb)
		return { is = "sl web", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSlWeb))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sl", { "web" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSlWeb)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSlWeb)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSlWeb)
		return made({ words.checked_text(value) }, {})
	end
	function command.app()
		--: returns(OfSlWeb)
		return made({ "--app" }, {})
	end
	function command.port()
		--: returns(OfSlWeb)
		return made({ "--port" }, {})
	end
	function command.json()
		--: returns(OfSlWeb)
		return made({ "--json" }, {})
	end
	function command.open()
		--: returns(OfSlWeb)
		return made({ "--open" }, {})
	end
	function command.foreground()
		--: returns(OfSlWeb)
		return made({ "--foreground" }, {})
	end
	function command.kill()
		--: returns(OfSlWeb)
		return made({ "--kill" }, {})
	end
	function command.force()
		--: returns(OfSlWeb)
		return made({ "--force" }, {})
	end
	function command.app_()
		--: returns(OfSlWeb)
		return made({ "--app" }, {})
	end
	M.web = command
end

return M
