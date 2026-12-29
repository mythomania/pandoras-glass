-- Made by lua/commands/from_manuals/typed.lua from 101 sources, sl absorb.help to sl web.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfSl = { is = "sl", words = List(String), places = List(Place) }
--: extends(OfSl, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSl })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", {  }, list)
	 end
	--: is_function(command.call, { List(OfSl) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSl })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSl })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSl })
	M.itself = command
end

--: OfSlAbsorb = { is = "sl absorb", words = List(String), places = List(Place) }
--: extends(OfSlAbsorb, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl absorb", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlAbsorb })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "absorb" }, list)
	 end
	--: is_function(command.call, { List(OfSlAbsorb) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlAbsorb })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlAbsorb })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlAbsorb })
	function command.apply_changes() return made({ "--apply-changes" }, {}) end
	--: is_function(command.apply_changes, {  }, { OfSlAbsorb })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlAbsorb })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfSlAbsorb })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfSlAbsorb })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlAbsorb })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlAbsorb })
	M.absorb = command
end

--: OfSlAdd = { is = "sl add", words = List(String), places = List(Place) }
--: extends(OfSlAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "add" }, list)
	 end
	--: is_function(command.call, { List(OfSlAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlAdd })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlAdd })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlAdd })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfSlAdd })
	function command.sparse() return made({ "--sparse" }, {}) end
	--: is_function(command.sparse, {  }, { OfSlAdd })
	M.add = command
end

--: OfSlAddremove = { is = "sl addremove", words = List(String), places = List(Place) }
--: extends(OfSlAddremove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl addremove", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlAddremove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "addremove" }, list)
	 end
	--: is_function(command.call, { List(OfSlAddremove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlAddremove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlAddremove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlAddremove })
	function command.similarity(value) return made({ "--similarity", words.text(value) }, {  }) end
	--: is_function(command.similarity, { String }, { OfSlAddremove })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlAddremove })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlAddremove })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfSlAddremove })
	M.addremove = command
end

--: OfSlAmend = { is = "sl amend", words = List(String), places = List(Place) }
--: extends(OfSlAmend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl amend", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlAmend })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "amend" }, list)
	 end
	--: is_function(command.call, { List(OfSlAmend) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlAmend })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlAmend })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlAmend })
	function command.addremove() return made({ "--addremove" }, {}) end
	--: is_function(command.addremove, {  }, { OfSlAmend })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfSlAmend })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfSlAmend })
	function command.no_move_detection() return made({ "--no-move-detection" }, {}) end
	--: is_function(command.no_move_detection, {  }, { OfSlAmend })
	function command.rebase() return made({ "--rebase" }, {}) end
	--: is_function(command.rebase, {  }, { OfSlAmend })
	function command.to(value) return made({ "--to", words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfSlAmend })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfSlAmend })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlAmend })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlAmend })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSlAmend })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfSlAmend })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlAmend })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfSlAmend })
	function command.stack() return made({ "--stack" }, {}) end
	--: is_function(command.stack, {  }, { OfSlAmend })
	M.amend = command
end

--: OfSlAnnotate = { is = "sl annotate", words = List(String), places = List(Place) }
--: extends(OfSlAnnotate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl annotate", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlAnnotate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "annotate" }, list)
	 end
	--: is_function(command.call, { List(OfSlAnnotate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlAnnotate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlAnnotate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlAnnotate })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlAnnotate })
	function command.no_follow() return made({ "--no-follow" }, {}) end
	--: is_function(command.no_follow, {  }, { OfSlAnnotate })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfSlAnnotate })
	function command.user() return made({ "--user" }, {}) end
	--: is_function(command.user, {  }, { OfSlAnnotate })
	function command.file() return made({ "--file" }, {}) end
	--: is_function(command.file, {  }, { OfSlAnnotate })
	function command.date() return made({ "--date" }, {}) end
	--: is_function(command.date, {  }, { OfSlAnnotate })
	function command.number() return made({ "--number" }, {}) end
	--: is_function(command.number, {  }, { OfSlAnnotate })
	function command.changeset() return made({ "--changeset" }, {}) end
	--: is_function(command.changeset, {  }, { OfSlAnnotate })
	function command.line_number() return made({ "--line-number" }, {}) end
	--: is_function(command.line_number, {  }, { OfSlAnnotate })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfSlAnnotate })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfSlAnnotate })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfSlAnnotate })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfSlAnnotate })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlAnnotate })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlAnnotate })
	function command.phabdiff() return made({ "--phabdiff" }, {}) end
	--: is_function(command.phabdiff, {  }, { OfSlAnnotate })
	M.annotate = command
end

--: OfSlArchive = { is = "sl archive", words = List(String), places = List(Place) }
--: extends(OfSlArchive, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl archive", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlArchive })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "archive" }, list)
	 end
	--: is_function(command.call, { List(OfSlArchive) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlArchive })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlArchive })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlArchive })
	function command.prefix(value) return made({ "--prefix", words.text(value) }, {  }) end
	--: is_function(command.prefix, { String }, { OfSlArchive })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlArchive })
	function command.type(value) return made({ "--type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfSlArchive })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlArchive })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlArchive })
	M.archive = command
end

--: OfSlBackout = { is = "sl backout", words = List(String), places = List(Place) }
--: extends(OfSlBackout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl backout", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlBackout })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "backout" }, list)
	 end
	--: is_function(command.call, { List(OfSlBackout) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlBackout })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlBackout })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlBackout })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfSlBackout })
	function command.no_commit() return made({ "--no-commit" }, {}) end
	--: is_function(command.no_commit, {  }, { OfSlBackout })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlBackout })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfSlBackout })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfSlBackout })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlBackout })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlBackout })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSlBackout })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfSlBackout })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlBackout })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfSlBackout })
	M.backout = command
end

--: OfSlBisect = { is = "sl bisect", words = List(String), places = List(Place) }
--: extends(OfSlBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl bisect", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlBisect })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "bisect" }, list)
	 end
	--: is_function(command.call, { List(OfSlBisect) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlBisect })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlBisect })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlBisect })
	function command.reset() return made({ "--reset" }, {}) end
	--: is_function(command.reset, {  }, { OfSlBisect })
	function command.good() return made({ "--good" }, {}) end
	--: is_function(command.good, {  }, { OfSlBisect })
	function command.bad() return made({ "--bad" }, {}) end
	--: is_function(command.bad, {  }, { OfSlBisect })
	function command.skip() return made({ "--skip" }, {}) end
	--: is_function(command.skip, {  }, { OfSlBisect })
	function command.extend() return made({ "--extend" }, {}) end
	--: is_function(command.extend, {  }, { OfSlBisect })
	function command.command(value) return made({ "--command", words.text(value) }, {  }) end
	--: is_function(command.command, { String }, { OfSlBisect })
	function command.noupdate() return made({ "--noupdate" }, {}) end
	--: is_function(command.noupdate, {  }, { OfSlBisect })
	function command.nosparseskip() return made({ "--nosparseskip" }, {}) end
	--: is_function(command.nosparseskip, {  }, { OfSlBisect })
	M.bisect = command
end

--: OfSlBlackbox = { is = "sl blackbox", words = List(String), places = List(Place) }
--: extends(OfSlBlackbox, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl blackbox", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlBlackbox })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "blackbox" }, list)
	 end
	--: is_function(command.call, { List(OfSlBlackbox) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlBlackbox })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlBlackbox })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlBlackbox })
	function command.start() return made({ "--start" }, {}) end
	--: is_function(command.start, {  }, { OfSlBlackbox })
	function command.end_(value) return made({ "--end", words.text(value) }, {  }) end
	--: is_function(command.end_, { String }, { OfSlBlackbox })
	M.blackbox = command
end

--: OfSlBookmark = { is = "sl bookmark", words = List(String), places = List(Place) }
--: extends(OfSlBookmark, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl bookmark", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlBookmark })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "bookmark" }, list)
	 end
	--: is_function(command.call, { List(OfSlBookmark) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlBookmark })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlBookmark })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlBookmark })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlBookmark })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlBookmark })
	function command.delete() return made({ "--delete" }, {}) end
	--: is_function(command.delete, {  }, { OfSlBookmark })
	function command.strip() return made({ "--strip" }, {}) end
	--: is_function(command.strip, {  }, { OfSlBookmark })
	function command.rename(value) return made({ "--rename", words.text(value) }, {  }) end
	--: is_function(command.rename, { String }, { OfSlBookmark })
	function command.inactive() return made({ "--inactive" }, {}) end
	--: is_function(command.inactive, {  }, { OfSlBookmark })
	function command.track(value) return made({ "--track", words.text(value) }, {  }) end
	--: is_function(command.track, { String }, { OfSlBookmark })
	function command.untrack() return made({ "--untrack" }, {}) end
	--: is_function(command.untrack, {  }, { OfSlBookmark })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfSlBookmark })
	function command.remote() return made({ "--remote" }, {}) end
	--: is_function(command.remote, {  }, { OfSlBookmark })
	function command.remote_path(value) return made({ "--remote-path", words.text(value) }, {  }) end
	--: is_function(command.remote_path, { String }, { OfSlBookmark })
	function command.list_subscriptions() return made({ "--list-subscriptions" }, {}) end
	--: is_function(command.list_subscriptions, {  }, { OfSlBookmark })
	M.bookmark = command
end

--: OfSlBranch = { is = "sl branch", words = List(String), places = List(Place) }
--: extends(OfSlBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl branch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlBranch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "branch" }, list)
	 end
	--: is_function(command.call, { List(OfSlBranch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlBranch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlBranch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlBranch })
	M.branch = command
end

--: OfSlBundle = { is = "sl bundle", words = List(String), places = List(Place) }
--: extends(OfSlBundle, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl bundle", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlBundle })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "bundle" }, list)
	 end
	--: is_function(command.call, { List(OfSlBundle) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlBundle })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlBundle })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlBundle })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlBundle })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlBundle })
	function command.base(value) return made({ "--base", words.text(value) }, {  }) end
	--: is_function(command.base, { String }, { OfSlBundle })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfSlBundle })
	function command.type(value) return made({ "--type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfSlBundle })
	M.bundle = command
end

--: OfSlCat = { is = "sl cat", words = List(String), places = List(Place) }
--: extends(OfSlCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl cat", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlCat })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "cat" }, list)
	 end
	--: is_function(command.call, { List(OfSlCat) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlCat })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlCat })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlCat })
	function command.output(value) return made({ "--output", words.text(value) }, {  }) end
	--: is_function(command.output, { String }, { OfSlCat })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlCat })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlCat })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlCat })
	M.cat = command
end

--: OfSlCheckserverbookmark = { is = "sl checkserverbookmark", words = List(String), places = List(Place) }
--: extends(OfSlCheckserverbookmark, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl checkserverbookmark", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlCheckserverbookmark })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "checkserverbookmark" }, list)
	 end
	--: is_function(command.call, { List(OfSlCheckserverbookmark) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlCheckserverbookmark })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlCheckserverbookmark })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlCheckserverbookmark })
	function command.path_() return made({ "--path" }, {}) end
	--: is_function(command.path_, {  }, { OfSlCheckserverbookmark })
	function command.name() return made({ "--name" }, {}) end
	--: is_function(command.name, {  }, { OfSlCheckserverbookmark })
	function command.hash() return made({ "--hash" }, {}) end
	--: is_function(command.hash, {  }, { OfSlCheckserverbookmark })
	function command.deleted() return made({ "--deleted" }, {}) end
	--: is_function(command.deleted, {  }, { OfSlCheckserverbookmark })
	M.checkserverbookmark = command
end

--: OfSlChistedit = { is = "sl chistedit", words = List(String), places = List(Place) }
--: extends(OfSlChistedit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl chistedit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlChistedit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "chistedit" }, list)
	 end
	--: is_function(command.call, { List(OfSlChistedit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlChistedit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlChistedit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlChistedit })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfSlChistedit })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlChistedit })
	M.chistedit = command
end

--: OfSlClean = { is = "sl clean", words = List(String), places = List(Place) }
--: extends(OfSlClean, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl clean", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlClean })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "clean" }, list)
	 end
	--: is_function(command.call, { List(OfSlClean) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlClean })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlClean })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlClean })
	function command.abort_on_err() return made({ "--abort-on-err" }, {}) end
	--: is_function(command.abort_on_err, {  }, { OfSlClean })
	function command.ignored() return made({ "--ignored" }, {}) end
	--: is_function(command.ignored, {  }, { OfSlClean })
	function command.dirs() return made({ "--dirs" }, {}) end
	--: is_function(command.dirs, {  }, { OfSlClean })
	function command.files() return made({ "--files" }, {}) end
	--: is_function(command.files, {  }, { OfSlClean })
	function command.print() return made({ "--print" }, {}) end
	--: is_function(command.print, {  }, { OfSlClean })
	function command.print0() return made({ "--print0" }, {}) end
	--: is_function(command.print0, {  }, { OfSlClean })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlClean })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlClean })
	M.clean = command
end

--: OfSlClone = { is = "sl clone", words = List(String), places = List(Place) }
--: extends(OfSlClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl clone", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlClone })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "clone" }, list)
	 end
	--: is_function(command.call, { List(OfSlClone) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlClone })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlClone })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlClone })
	function command.noupdate() return made({ "--noupdate" }, {}) end
	--: is_function(command.noupdate, {  }, { OfSlClone })
	function command.updaterev(value) return made({ "--updaterev", words.text(value) }, {  }) end
	--: is_function(command.updaterev, { String }, { OfSlClone })
	function command.enable_profile(value) return made({ "--enable-profile", words.text(value) }, {  }) end
	--: is_function(command.enable_profile, { String }, { OfSlClone })
	M.clone = command
end

--: OfSlCommit = { is = "sl commit", words = List(String), places = List(Place) }
--: extends(OfSlCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl commit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlCommit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "commit" }, list)
	 end
	--: is_function(command.call, { List(OfSlCommit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlCommit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlCommit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlCommit })
	function command.addremove() return made({ "--addremove" }, {}) end
	--: is_function(command.addremove, {  }, { OfSlCommit })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfSlCommit })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfSlCommit })
	function command.reuse_message(value) return made({ "--reuse-message", words.text(value) }, {  }) end
	--: is_function(command.reuse_message, { String }, { OfSlCommit })
	function command.no_move_detection() return made({ "--no-move-detection" }, {}) end
	--: is_function(command.no_move_detection, {  }, { OfSlCommit })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlCommit })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlCommit })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSlCommit })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfSlCommit })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlCommit })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfSlCommit })
	M.commit = command
end

--: OfSlConfig = { is = "sl config", words = List(String), places = List(Place) }
--: extends(OfSlConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl config", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlConfig })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "config" }, list)
	 end
	--: is_function(command.call, { List(OfSlConfig) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlConfig })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlConfig })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlConfig })
	function command.t(value) return made({ "-t" .. words.text(value) }, {  }) end
	--: is_function(command.t, { String }, { OfSlConfig })
	M.config = command
end

--: OfSlConfigfile = { is = "sl configfile", words = List(String), places = List(Place) }
--: extends(OfSlConfigfile, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl configfile", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlConfigfile })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "configfile" }, list)
	 end
	--: is_function(command.call, { List(OfSlConfigfile) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlConfigfile })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlConfigfile })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlConfigfile })
	function command.user() return made({ "--user" }, {}) end
	--: is_function(command.user, {  }, { OfSlConfigfile })
	function command.local_() return made({ "--local" }, {}) end
	--: is_function(command.local_, {  }, { OfSlConfigfile })
	function command.system() return made({ "--system" }, {}) end
	--: is_function(command.system, {  }, { OfSlConfigfile })
	M.configfile = command
end

--: OfSlCopy = { is = "sl copy", words = List(String), places = List(Place) }
--: extends(OfSlCopy, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl copy", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlCopy })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "copy" }, list)
	 end
	--: is_function(command.call, { List(OfSlCopy) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlCopy })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlCopy })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlCopy })
	function command.mark() return made({ "--mark" }, {}) end
	--: is_function(command.mark, {  }, { OfSlCopy })
	function command.amend() return made({ "--amend" }, {}) end
	--: is_function(command.amend, {  }, { OfSlCopy })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlCopy })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlCopy })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlCopy })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfSlCopy })
	M.copy = command
end

--: OfSlDiff = { is = "sl diff", words = List(String), places = List(Place) }
--: extends(OfSlDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "diff" }, list)
	 end
	--: is_function(command.call, { List(OfSlDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlDiff })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlDiff })
	function command.change(value) return made({ "--change", words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfSlDiff })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfSlDiff })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfSlDiff })
	function command.binary() return made({ "--binary" }, {}) end
	--: is_function(command.binary, {  }, { OfSlDiff })
	function command.nodates() return made({ "--nodates" }, {}) end
	--: is_function(command.nodates, {  }, { OfSlDiff })
	function command.noprefix() return made({ "--noprefix" }, {}) end
	--: is_function(command.noprefix, {  }, { OfSlDiff })
	function command.show_function() return made({ "--show-function" }, {}) end
	--: is_function(command.show_function, {  }, { OfSlDiff })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfSlDiff })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfSlDiff })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfSlDiff })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfSlDiff })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfSlDiff })
	function command.unified(value) return made({ "--unified", words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfSlDiff })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfSlDiff })
	function command.root(value) return made({ "--root", value.path }, { value }) end
	--: is_function(command.root, { Place }, { OfSlDiff })
	function command.only_files_in_revs() return made({ "--only-files-in-revs" }, {}) end
	--: is_function(command.only_files_in_revs, {  }, { OfSlDiff })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlDiff })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlDiff })
	function command.sparse() return made({ "--sparse" }, {}) end
	--: is_function(command.sparse, {  }, { OfSlDiff })
	M.diff = command
end

--: OfSlExport = { is = "sl export", words = List(String), places = List(Place) }
--: extends(OfSlExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl export", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlExport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "export" }, list)
	 end
	--: is_function(command.call, { List(OfSlExport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlExport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlExport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlExport })
	function command.output(value) return made({ "--output", words.text(value) }, {  }) end
	--: is_function(command.output, { String }, { OfSlExport })
	function command.switch_parent() return made({ "--switch-parent" }, {}) end
	--: is_function(command.switch_parent, {  }, { OfSlExport })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlExport })
	function command.pattern(value) return made({ "--pattern", words.text(value) }, {  }) end
	--: is_function(command.pattern, { String }, { OfSlExport })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfSlExport })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfSlExport })
	function command.binary() return made({ "--binary" }, {}) end
	--: is_function(command.binary, {  }, { OfSlExport })
	function command.nodates() return made({ "--nodates" }, {}) end
	--: is_function(command.nodates, {  }, { OfSlExport })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlExport })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlExport })
	M.export = command
end

--: OfSlFiles = { is = "sl files", words = List(String), places = List(Place) }
--: extends(OfSlFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl files", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlFiles })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "files" }, list)
	 end
	--: is_function(command.call, { List(OfSlFiles) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlFiles })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlFiles })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlFiles })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlFiles })
	function command.print0() return made({ "--print0" }, {}) end
	--: is_function(command.print0, {  }, { OfSlFiles })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlFiles })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlFiles })
	M.files = command
end

--: OfSlFold = { is = "sl fold", words = List(String), places = List(Place) }
--: extends(OfSlFold, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl fold", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlFold })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "fold" }, list)
	 end
	--: is_function(command.call, { List(OfSlFold) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlFold })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlFold })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlFold })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlFold })
	function command.exact() return made({ "--exact" }, {}) end
	--: is_function(command.exact, {  }, { OfSlFold })
	function command.from() return made({ "--from" }, {}) end
	--: is_function(command.from, {  }, { OfSlFold })
	function command.no_rebase() return made({ "--no-rebase" }, {}) end
	--: is_function(command.no_rebase, {  }, { OfSlFold })
	function command.reuse_message(value) return made({ "--reuse-message", words.text(value) }, {  }) end
	--: is_function(command.reuse_message, { String }, { OfSlFold })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSlFold })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfSlFold })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlFold })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfSlFold })
	M.fold = command
end

--: OfSlForget = { is = "sl forget", words = List(String), places = List(Place) }
--: extends(OfSlForget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl forget", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlForget })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "forget" }, list)
	 end
	--: is_function(command.call, { List(OfSlForget) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlForget })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlForget })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlForget })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlForget })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlForget })
	M.forget = command
end

--: OfSlGithelp = { is = "sl githelp", words = List(String), places = List(Place) }
--: extends(OfSlGithelp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl githelp", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlGithelp })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "githelp" }, list)
	 end
	--: is_function(command.call, { List(OfSlGithelp) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlGithelp })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlGithelp })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlGithelp })
	M.githelp = command
end

--: OfSlGoto = { is = "sl goto", words = List(String), places = List(Place) }
--: extends(OfSlGoto, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl goto", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlGoto })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "goto" }, list)
	 end
	--: is_function(command.call, { List(OfSlGoto) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlGoto })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlGoto })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlGoto })
	function command.check() return made({ "--check" }, {}) end
	--: is_function(command.check, {  }, { OfSlGoto })
	function command.clean() return made({ "--clean" }, {}) end
	--: is_function(command.clean, {  }, { OfSlGoto })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfSlGoto })
	function command.clean_() return made({ "--clean" }, {}) end
	--: is_function(command.clean_, {  }, { OfSlGoto })
	function command.check_() return made({ "--check" }, {}) end
	--: is_function(command.check_, {  }, { OfSlGoto })
	function command.merge_() return made({ "--merge" }, {}) end
	--: is_function(command.merge_, {  }, { OfSlGoto })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlGoto })
	function command.inactive() return made({ "--inactive" }, {}) end
	--: is_function(command.inactive, {  }, { OfSlGoto })
	function command.bookmark() return made({ "--bookmark" }, {}) end
	--: is_function(command.bookmark, {  }, { OfSlGoto })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfSlGoto })
	M.goto_ = command
end

--: OfSlGraft = { is = "sl graft", words = List(String), places = List(Place) }
--: extends(OfSlGraft, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl graft", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlGraft })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "graft" }, list)
	 end
	--: is_function(command.call, { List(OfSlGraft) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlGraft })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlGraft })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlGraft })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlGraft })
	function command.continue() return made({ "--continue" }, {}) end
	--: is_function(command.continue, {  }, { OfSlGraft })
	function command.abort() return made({ "--abort" }, {}) end
	--: is_function(command.abort, {  }, { OfSlGraft })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfSlGraft })
	function command.log() return made({ "--log" }, {}) end
	--: is_function(command.log, {  }, { OfSlGraft })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlGraft })
	function command.currentdate() return made({ "--currentdate" }, {}) end
	--: is_function(command.currentdate, {  }, { OfSlGraft })
	function command.currentuser() return made({ "--currentuser" }, {}) end
	--: is_function(command.currentuser, {  }, { OfSlGraft })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlGraft })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfSlGraft })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfSlGraft })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfSlGraft })
	M.graft = command
end

--: OfSlGrep = { is = "sl grep", words = List(String), places = List(Place) }
--: extends(OfSlGrep, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl grep", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlGrep })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "grep" }, list)
	 end
	--: is_function(command.call, { List(OfSlGrep) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlGrep })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlGrep })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlGrep })
	function command.after_context(value) return made({ "--after-context", words.number(value) }, {  }) end
	--: is_function(command.after_context, { Number }, { OfSlGrep })
	function command.before_context(value) return made({ "--before-context", words.number(value) }, {  }) end
	--: is_function(command.before_context, { Number }, { OfSlGrep })
	function command.context(value) return made({ "--context", words.number(value) }, {  }) end
	--: is_function(command.context, { Number }, { OfSlGrep })
	function command.ignore_case() return made({ "--ignore-case" }, {}) end
	--: is_function(command.ignore_case, {  }, { OfSlGrep })
	function command.files_with_matches() return made({ "--files-with-matches" }, {}) end
	--: is_function(command.files_with_matches, {  }, { OfSlGrep })
	function command.line_number() return made({ "--line-number" }, {}) end
	--: is_function(command.line_number, {  }, { OfSlGrep })
	function command.invert_match() return made({ "--invert-match" }, {}) end
	--: is_function(command.invert_match, {  }, { OfSlGrep })
	function command.word_regexp() return made({ "--word-regexp" }, {}) end
	--: is_function(command.word_regexp, {  }, { OfSlGrep })
	function command.extended_regexp() return made({ "--extended-regexp" }, {}) end
	--: is_function(command.extended_regexp, {  }, { OfSlGrep })
	function command.fixed_strings() return made({ "--fixed-strings" }, {}) end
	--: is_function(command.fixed_strings, {  }, { OfSlGrep })
	function command.perl_regexp() return made({ "--perl-regexp" }, {}) end
	--: is_function(command.perl_regexp, {  }, { OfSlGrep })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlGrep })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlGrep })
	M.grep = command
end

--: OfSlHeads = { is = "sl heads", words = List(String), places = List(Place) }
--: extends(OfSlHeads, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl heads", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlHeads })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "heads" }, list)
	 end
	--: is_function(command.call, { List(OfSlHeads) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlHeads })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlHeads })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlHeads })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlHeads })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfSlHeads })
	M.heads = command
end

--: OfSlHide = { is = "sl hide", words = List(String), places = List(Place) }
--: extends(OfSlHide, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl hide", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlHide })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "hide" }, list)
	 end
	--: is_function(command.call, { List(OfSlHide) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlHide })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlHide })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlHide })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlHide })
	function command.cleanup() return made({ "--cleanup" }, {}) end
	--: is_function(command.cleanup, {  }, { OfSlHide })
	function command.bookmark(value) return made({ "--bookmark", words.text(value) }, {  }) end
	--: is_function(command.bookmark, { String }, { OfSlHide })
	M.hide = command
end

--: OfSlHint = { is = "sl hint", words = List(String), places = List(Place) }
--: extends(OfSlHint, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl hint", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlHint })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "hint" }, list)
	 end
	--: is_function(command.call, { List(OfSlHint) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlHint })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlHint })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlHint })
	function command.ack() return made({ "--ack" }, {}) end
	--: is_function(command.ack, {  }, { OfSlHint })
	M.hint = command
end

--: OfSlHistedit = { is = "sl histedit", words = List(String), places = List(Place) }
--: extends(OfSlHistedit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl histedit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlHistedit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "histedit" }, list)
	 end
	--: is_function(command.call, { List(OfSlHistedit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlHistedit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlHistedit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlHistedit })
	function command.commands(value) return made({ "--commands", value.path }, { value }) end
	--: is_function(command.commands, { Place }, { OfSlHistedit })
	function command.continue() return made({ "--continue" }, {}) end
	--: is_function(command.continue, {  }, { OfSlHistedit })
	function command.edit_plan() return made({ "--edit-plan" }, {}) end
	--: is_function(command.edit_plan, {  }, { OfSlHistedit })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfSlHistedit })
	function command.abort() return made({ "--abort" }, {}) end
	--: is_function(command.abort, {  }, { OfSlHistedit })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlHistedit })
	function command.retry() return made({ "--retry" }, {}) end
	--: is_function(command.retry, {  }, { OfSlHistedit })
	function command.show_plan() return made({ "--show-plan" }, {}) end
	--: is_function(command.show_plan, {  }, { OfSlHistedit })
	M.histedit = command
end

--: OfSlHistgrep = { is = "sl histgrep", words = List(String), places = List(Place) }
--: extends(OfSlHistgrep, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl histgrep", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlHistgrep })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "histgrep" }, list)
	 end
	--: is_function(command.call, { List(OfSlHistgrep) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlHistgrep })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlHistgrep })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlHistgrep })
	function command.print0() return made({ "--print0" }, {}) end
	--: is_function(command.print0, {  }, { OfSlHistgrep })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfSlHistgrep })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfSlHistgrep })
	function command.follow() return made({ "--follow" }, {}) end
	--: is_function(command.follow, {  }, { OfSlHistgrep })
	function command.ignore_case() return made({ "--ignore-case" }, {}) end
	--: is_function(command.ignore_case, {  }, { OfSlHistgrep })
	function command.files_with_matches() return made({ "--files-with-matches" }, {}) end
	--: is_function(command.files_with_matches, {  }, { OfSlHistgrep })
	function command.line_number() return made({ "--line-number" }, {}) end
	--: is_function(command.line_number, {  }, { OfSlHistgrep })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlHistgrep })
	function command.user() return made({ "--user" }, {}) end
	--: is_function(command.user, {  }, { OfSlHistgrep })
	function command.date() return made({ "--date" }, {}) end
	--: is_function(command.date, {  }, { OfSlHistgrep })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlHistgrep })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlHistgrep })
	M.histgrep = command
end

--: OfSlIdentify = { is = "sl identify", words = List(String), places = List(Place) }
--: extends(OfSlIdentify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl identify", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlIdentify })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "identify" }, list)
	 end
	--: is_function(command.call, { List(OfSlIdentify) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlIdentify })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlIdentify })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlIdentify })
	function command.b() return made({ "-b" }, {}) end
	--: is_function(command.b, {  }, { OfSlIdentify })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfSlIdentify })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlIdentify })
	function command.num() return made({ "--num" }, {}) end
	--: is_function(command.num, {  }, { OfSlIdentify })
	function command.id() return made({ "--id" }, {}) end
	--: is_function(command.id, {  }, { OfSlIdentify })
	function command.bookmarks() return made({ "--bookmarks" }, {}) end
	--: is_function(command.bookmarks, {  }, { OfSlIdentify })
	M.identify = command
end

--: OfSlImport = { is = "sl import", words = List(String), places = List(Place) }
--: extends(OfSlImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl import", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlImport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "import" }, list)
	 end
	--: is_function(command.call, { List(OfSlImport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlImport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlImport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlImport })
	function command.strip(value) return made({ "--strip", words.number(value) }, {  }) end
	--: is_function(command.strip, { Number }, { OfSlImport })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfSlImport })
	function command.no_commit() return made({ "--no-commit" }, {}) end
	--: is_function(command.no_commit, {  }, { OfSlImport })
	function command.bypass() return made({ "--bypass" }, {}) end
	--: is_function(command.bypass, {  }, { OfSlImport })
	function command.partial() return made({ "--partial" }, {}) end
	--: is_function(command.partial, {  }, { OfSlImport })
	function command.exact() return made({ "--exact" }, {}) end
	--: is_function(command.exact, {  }, { OfSlImport })
	function command.prefix(value) return made({ "--prefix", value.path }, { value }) end
	--: is_function(command.prefix, { Place }, { OfSlImport })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSlImport })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfSlImport })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlImport })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfSlImport })
	function command.similarity(value) return made({ "--similarity", words.text(value) }, {  }) end
	--: is_function(command.similarity, { String }, { OfSlImport })
	M.import = command
end

--: OfSlInit = { is = "sl init", words = List(String), places = List(Place) }
--: extends(OfSlInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl init", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlInit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "init" }, list)
	 end
	--: is_function(command.call, { List(OfSlInit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlInit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlInit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlInit })
	M.init = command
end

--: OfSlJournal = { is = "sl journal", words = List(String), places = List(Place) }
--: extends(OfSlJournal, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl journal", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlJournal })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "journal" }, list)
	 end
	--: is_function(command.call, { List(OfSlJournal) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlJournal })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlJournal })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlJournal })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfSlJournal })
	function command.commits() return made({ "--commits" }, {}) end
	--: is_function(command.commits, {  }, { OfSlJournal })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfSlJournal })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfSlJournal })
	function command.limit(value) return made({ "--limit", words.number(value) }, {  }) end
	--: is_function(command.limit, { Number }, { OfSlJournal })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfSlJournal })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfSlJournal })
	M.journal = command
end

--: OfSlLog = { is = "sl log", words = List(String), places = List(Place) }
--: extends(OfSlLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl log", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlLog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "log" }, list)
	 end
	--: is_function(command.call, { List(OfSlLog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlLog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlLog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlLog })
	function command.follow() return made({ "--follow" }, {}) end
	--: is_function(command.follow, {  }, { OfSlLog })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlLog })
	function command.copies() return made({ "--copies" }, {}) end
	--: is_function(command.copies, {  }, { OfSlLog })
	function command.keyword(value) return made({ "--keyword", words.text(value) }, {  }) end
	--: is_function(command.keyword, { String }, { OfSlLog })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlLog })
	function command.removed() return made({ "--removed" }, {}) end
	--: is_function(command.removed, {  }, { OfSlLog })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfSlLog })
	function command.prune(value) return made({ "--prune", words.text(value) }, {  }) end
	--: is_function(command.prune, { String }, { OfSlLog })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfSlLog })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfSlLog })
	function command.limit(value) return made({ "--limit", words.number(value) }, {  }) end
	--: is_function(command.limit, { Number }, { OfSlLog })
	function command.no_merges() return made({ "--no-merges" }, {}) end
	--: is_function(command.no_merges, {  }, { OfSlLog })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfSlLog })
	function command.graph() return made({ "--graph" }, {}) end
	--: is_function(command.graph, {  }, { OfSlLog })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfSlLog })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlLog })
	function command.exclude() return made({ "--exclude" }, {}) end
	--: is_function(command.exclude, {  }, { OfSlLog })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfSlLog })
	function command.sparse() return made({ "--sparse" }, {}) end
	--: is_function(command.sparse, {  }, { OfSlLog })
	function command.remote() return made({ "--remote" }, {}) end
	--: is_function(command.remote, {  }, { OfSlLog })
	M.log = command
end

--: OfSlMerge = { is = "sl merge", words = List(String), places = List(Place) }
--: extends(OfSlMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl merge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlMerge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "merge" }, list)
	 end
	--: is_function(command.call, { List(OfSlMerge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlMerge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlMerge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlMerge })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlMerge })
	function command.preview() return made({ "--preview" }, {}) end
	--: is_function(command.preview, {  }, { OfSlMerge })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfSlMerge })
	M.merge = command
end

--: OfSlMetaedit = { is = "sl metaedit", words = List(String), places = List(Place) }
--: extends(OfSlMetaedit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl metaedit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlMetaedit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "metaedit" }, list)
	 end
	--: is_function(command.call, { List(OfSlMetaedit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlMetaedit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlMetaedit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlMetaedit })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlMetaedit })
	function command.fold() return made({ "--fold" }, {}) end
	--: is_function(command.fold, {  }, { OfSlMetaedit })
	function command.batch() return made({ "--batch" }, {}) end
	--: is_function(command.batch, {  }, { OfSlMetaedit })
	function command.json_input_file(value) return made({ "--json-input-file", words.text(value) }, {  }) end
	--: is_function(command.json_input_file, { String }, { OfSlMetaedit })
	function command.reuse_message(value) return made({ "--reuse-message", words.text(value) }, {  }) end
	--: is_function(command.reuse_message, { String }, { OfSlMetaedit })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSlMetaedit })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfSlMetaedit })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlMetaedit })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfSlMetaedit })
	M.metaedit = command
end

--: OfSlNext = { is = "sl next", words = List(String), places = List(Place) }
--: extends(OfSlNext, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl next", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlNext })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "next" }, list)
	 end
	--: is_function(command.call, { List(OfSlNext) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlNext })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlNext })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlNext })
	function command.newest() return made({ "--newest" }, {}) end
	--: is_function(command.newest, {  }, { OfSlNext })
	function command.rebase() return made({ "--rebase" }, {}) end
	--: is_function(command.rebase, {  }, { OfSlNext })
	function command.top() return made({ "--top" }, {}) end
	--: is_function(command.top, {  }, { OfSlNext })
	function command.bookmark() return made({ "--bookmark" }, {}) end
	--: is_function(command.bookmark, {  }, { OfSlNext })
	function command.no_activate_bookmark() return made({ "--no-activate-bookmark" }, {}) end
	--: is_function(command.no_activate_bookmark, {  }, { OfSlNext })
	function command.towards(value) return made({ "--towards", words.text(value) }, {  }) end
	--: is_function(command.towards, { String }, { OfSlNext })
	function command.clean() return made({ "--clean" }, {}) end
	--: is_function(command.clean, {  }, { OfSlNext })
	function command.move_bookmark() return made({ "--move-bookmark" }, {}) end
	--: is_function(command.move_bookmark, {  }, { OfSlNext })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfSlNext })
	function command.check() return made({ "--check" }, {}) end
	--: is_function(command.check, {  }, { OfSlNext })
	M.next = command
end

--: OfSlPaths = { is = "sl paths", words = List(String), places = List(Place) }
--: extends(OfSlPaths, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl paths", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlPaths })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "paths" }, list)
	 end
	--: is_function(command.call, { List(OfSlPaths) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlPaths })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlPaths })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlPaths })
	function command.delete(value) return made({ "--delete", words.text(value) }, {  }) end
	--: is_function(command.delete, { String }, { OfSlPaths })
	function command.add(value, value_2) return made({ "--add", words.text(value), value_2.path }, { value_2 }) end
	--: is_function(command.add, { String, Place }, { OfSlPaths })
	M.paths = command
end

--: OfSlPhase = { is = "sl phase", words = List(String), places = List(Place) }
--: extends(OfSlPhase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl phase", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlPhase })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "phase" }, list)
	 end
	--: is_function(command.call, { List(OfSlPhase) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlPhase })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlPhase })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlPhase })
	function command.public() return made({ "--public" }, {}) end
	--: is_function(command.public, {  }, { OfSlPhase })
	function command.draft() return made({ "--draft" }, {}) end
	--: is_function(command.draft, {  }, { OfSlPhase })
	function command.secret() return made({ "--secret" }, {}) end
	--: is_function(command.secret, {  }, { OfSlPhase })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlPhase })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlPhase })
	M.phase = command
end

--: OfSlPrefetch = { is = "sl prefetch", words = List(String), places = List(Place) }
--: extends(OfSlPrefetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl prefetch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlPrefetch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "prefetch" }, list)
	 end
	--: is_function(command.call, { List(OfSlPrefetch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlPrefetch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlPrefetch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlPrefetch })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlPrefetch })
	function command.base(value) return made({ "--base", words.text(value) }, {  }) end
	--: is_function(command.base, { String }, { OfSlPrefetch })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlPrefetch })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlPrefetch })
	M.prefetch = command
end

--: OfSlPrevious = { is = "sl previous", words = List(String), places = List(Place) }
--: extends(OfSlPrevious, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl previous", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlPrevious })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "previous" }, list)
	 end
	--: is_function(command.call, { List(OfSlPrevious) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlPrevious })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlPrevious })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlPrevious })
	function command.newest() return made({ "--newest" }, {}) end
	--: is_function(command.newest, {  }, { OfSlPrevious })
	function command.bottom() return made({ "--bottom" }, {}) end
	--: is_function(command.bottom, {  }, { OfSlPrevious })
	function command.bookmark() return made({ "--bookmark" }, {}) end
	--: is_function(command.bookmark, {  }, { OfSlPrevious })
	function command.no_activate_bookmark() return made({ "--no-activate-bookmark" }, {}) end
	--: is_function(command.no_activate_bookmark, {  }, { OfSlPrevious })
	function command.clean() return made({ "--clean" }, {}) end
	--: is_function(command.clean, {  }, { OfSlPrevious })
	function command.move_bookmark() return made({ "--move-bookmark" }, {}) end
	--: is_function(command.move_bookmark, {  }, { OfSlPrevious })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfSlPrevious })
	function command.check() return made({ "--check" }, {}) end
	--: is_function(command.check, {  }, { OfSlPrevious })
	M.previous = command
end

--: OfSlPull = { is = "sl pull", words = List(String), places = List(Place) }
--: extends(OfSlPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl pull", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlPull })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "pull" }, list)
	 end
	--: is_function(command.call, { List(OfSlPull) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlPull })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlPull })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlPull })
	function command.update() return made({ "--update" }, {}) end
	--: is_function(command.update, {  }, { OfSlPull })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlPull })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlPull })
	function command.bookmark() return made({ "--bookmark" }, {}) end
	--: is_function(command.bookmark, {  }, { OfSlPull })
	function command.rebase() return made({ "--rebase" }, {}) end
	--: is_function(command.rebase, {  }, { OfSlPull })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfSlPull })
	function command.dest(value) return made({ "--dest", words.text(value) }, {  }) end
	--: is_function(command.dest, { String }, { OfSlPull })
	M.pull = command
end

--: OfSlPurge = { is = "sl purge", words = List(String), places = List(Place) }
--: extends(OfSlPurge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl purge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlPurge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "purge" }, list)
	 end
	--: is_function(command.call, { List(OfSlPurge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlPurge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlPurge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlPurge })
	function command.abort_on_err() return made({ "--abort-on-err" }, {}) end
	--: is_function(command.abort_on_err, {  }, { OfSlPurge })
	function command.ignored() return made({ "--ignored" }, {}) end
	--: is_function(command.ignored, {  }, { OfSlPurge })
	function command.dirs() return made({ "--dirs" }, {}) end
	--: is_function(command.dirs, {  }, { OfSlPurge })
	function command.files() return made({ "--files" }, {}) end
	--: is_function(command.files, {  }, { OfSlPurge })
	function command.print() return made({ "--print" }, {}) end
	--: is_function(command.print, {  }, { OfSlPurge })
	function command.print0() return made({ "--print0" }, {}) end
	--: is_function(command.print0, {  }, { OfSlPurge })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlPurge })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlPurge })
	M.purge = command
end

--: OfSlPush = { is = "sl push", words = List(String), places = List(Place) }
--: extends(OfSlPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl push", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlPush })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "push" }, list)
	 end
	--: is_function(command.call, { List(OfSlPush) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlPush })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlPush })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlPush })
	function command.to(value) return made({ "--to", words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfSlPush })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlPush })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlPush })
	function command.to_(value) return made({ "--to", words.text(value) }, {  }) end
	--: is_function(command.to_, { String }, { OfSlPush })
	function command.delete(value) return made({ "--delete", words.text(value) }, {  }) end
	--: is_function(command.delete, { String }, { OfSlPush })
	function command.create() return made({ "--create" }, {}) end
	--: is_function(command.create, {  }, { OfSlPush })
	M.push = command
end

--: OfSlRebase = { is = "sl rebase", words = List(String), places = List(Place) }
--: extends(OfSlRebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl rebase", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlRebase })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "rebase" }, list)
	 end
	--: is_function(command.call, { List(OfSlRebase) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlRebase })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlRebase })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlRebase })
	function command.source(value) return made({ "--source", words.text(value) }, {  }) end
	--: is_function(command.source, { String }, { OfSlRebase })
	function command.base(value) return made({ "--base", words.text(value) }, {  }) end
	--: is_function(command.base, { String }, { OfSlRebase })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlRebase })
	function command.dest() return made({ "--dest" }, {}) end
	--: is_function(command.dest, {  }, { OfSlRebase })
	function command.collapse() return made({ "--collapse" }, {}) end
	--: is_function(command.collapse, {  }, { OfSlRebase })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSlRebase })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfSlRebase })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfSlRebase })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfSlRebase })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfSlRebase })
	function command.continue() return made({ "--continue" }, {}) end
	--: is_function(command.continue, {  }, { OfSlRebase })
	function command.abort() return made({ "--abort" }, {}) end
	--: is_function(command.abort, {  }, { OfSlRebase })
	function command.quit() return made({ "--quit" }, {}) end
	--: is_function(command.quit, {  }, { OfSlRebase })
	function command.restack() return made({ "--restack" }, {}) end
	--: is_function(command.restack, {  }, { OfSlRebase })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfSlRebase })
	M.rebase = command
end

--: OfSlRecord = { is = "sl record", words = List(String), places = List(Place) }
--: extends(OfSlRecord, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl record", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlRecord })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "record" }, list)
	 end
	--: is_function(command.call, { List(OfSlRecord) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlRecord })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlRecord })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlRecord })
	function command.addremove() return made({ "--addremove" }, {}) end
	--: is_function(command.addremove, {  }, { OfSlRecord })
	function command.amend() return made({ "--amend" }, {}) end
	--: is_function(command.amend, {  }, { OfSlRecord })
	function command.secret() return made({ "--secret" }, {}) end
	--: is_function(command.secret, {  }, { OfSlRecord })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfSlRecord })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSlRecord })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfSlRecord })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlRecord })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfSlRecord })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfSlRecord })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfSlRecord })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfSlRecord })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfSlRecord })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlRecord })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlRecord })
	M.record = command
end

--: OfSlRedo = { is = "sl redo", words = List(String), places = List(Place) }
--: extends(OfSlRedo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl redo", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlRedo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "redo" }, list)
	 end
	--: is_function(command.call, { List(OfSlRedo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlRedo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlRedo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlRedo })
	function command.preview() return made({ "--preview" }, {}) end
	--: is_function(command.preview, {  }, { OfSlRedo })
	M.redo = command
end

--: OfSlRemove = { is = "sl remove", words = List(String), places = List(Place) }
--: extends(OfSlRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl remove", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlRemove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "remove" }, list)
	 end
	--: is_function(command.call, { List(OfSlRemove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlRemove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlRemove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlRemove })
	function command.mark() return made({ "--mark" }, {}) end
	--: is_function(command.mark, {  }, { OfSlRemove })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlRemove })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlRemove })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlRemove })
	M.remove = command
end

--: OfSlRename = { is = "sl rename", words = List(String), places = List(Place) }
--: extends(OfSlRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl rename", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlRename })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "rename" }, list)
	 end
	--: is_function(command.call, { List(OfSlRename) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlRename })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlRename })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlRename })
	function command.mark() return made({ "--mark" }, {}) end
	--: is_function(command.mark, {  }, { OfSlRename })
	function command.amend() return made({ "--amend" }, {}) end
	--: is_function(command.amend, {  }, { OfSlRename })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlRename })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlRename })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlRename })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfSlRename })
	M.rename = command
end

--: OfSlResolve = { is = "sl resolve", words = List(String), places = List(Place) }
--: extends(OfSlResolve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl resolve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlResolve })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "resolve" }, list)
	 end
	--: is_function(command.call, { List(OfSlResolve) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlResolve })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlResolve })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlResolve })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfSlResolve })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfSlResolve })
	function command.mark() return made({ "--mark" }, {}) end
	--: is_function(command.mark, {  }, { OfSlResolve })
	function command.unmark() return made({ "--unmark" }, {}) end
	--: is_function(command.unmark, {  }, { OfSlResolve })
	function command.no_status() return made({ "--no-status" }, {}) end
	--: is_function(command.no_status, {  }, { OfSlResolve })
	function command.root_relative() return made({ "--root-relative" }, {}) end
	--: is_function(command.root_relative, {  }, { OfSlResolve })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfSlResolve })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlResolve })
	function command.exclude() return made({ "--exclude" }, {}) end
	--: is_function(command.exclude, {  }, { OfSlResolve })
	function command.skip() return made({ "--skip" }, {}) end
	--: is_function(command.skip, {  }, { OfSlResolve })
	M.resolve = command
end

--: OfSlRevert = { is = "sl revert", words = List(String), places = List(Place) }
--: extends(OfSlRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl revert", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlRevert })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "revert" }, list)
	 end
	--: is_function(command.call, { List(OfSlRevert) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlRevert })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlRevert })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlRevert })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfSlRevert })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlRevert })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlRevert })
	function command.no_backup() return made({ "--no-backup" }, {}) end
	--: is_function(command.no_backup, {  }, { OfSlRevert })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfSlRevert })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlRevert })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlRevert })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfSlRevert })
	M.revert = command
end

--: OfSlRevisions = { is = "sl revisions", words = List(String), places = List(Place) }
--: extends(OfSlRevisions, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl revisions", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlRevisions })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "revisions" }, list)
	 end
	--: is_function(command.call, { List(OfSlRevisions) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlRevisions })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlRevisions })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlRevisions })
	function command.f() return made({ "-f" }, {}) end
	--: is_function(command.f, {  }, { OfSlRevisions })
	function command.d(value) return made({ "-d", words.text(value) }, {  }) end
	--: is_function(command.d, { String }, { OfSlRevisions })
	function command.k(value) return made({ "-k", words.text(value) }, {  }) end
	--: is_function(command.k, { String }, { OfSlRevisions })
	function command.m() return made({ "-m" }, {}) end
	--: is_function(command.m, {  }, { OfSlRevisions })
	function command.u(value) return made({ "-u", words.text(value) }, {  }) end
	--: is_function(command.u, { String }, { OfSlRevisions })
	function command.b(value) return made({ "-b", words.text(value) }, {  }) end
	--: is_function(command.b, { String }, { OfSlRevisions })
	function command.P(value) return made({ "-P", words.text(value) }, {  }) end
	--: is_function(command.P, { String }, { OfSlRevisions })
	function command.l(value) return made({ "-l", words.text(value) }, {  }) end
	--: is_function(command.l, { String }, { OfSlRevisions })
	M.revisions = command
end

--: OfSlRoot = { is = "sl root", words = List(String), places = List(Place) }
--: extends(OfSlRoot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl root", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlRoot })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "root" }, list)
	 end
	--: is_function(command.call, { List(OfSlRoot) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlRoot })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlRoot })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlRoot })
	function command.shared() return made({ "--shared" }, {}) end
	--: is_function(command.shared, {  }, { OfSlRoot })
	M.root = command
end

--: OfSlServe = { is = "sl serve", words = List(String), places = List(Place) }
--: extends(OfSlServe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl serve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlServe })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "serve" }, list)
	 end
	--: is_function(command.call, { List(OfSlServe) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlServe })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlServe })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlServe })
	function command.accesslog(value) return made({ "--accesslog", value.path }, { value }) end
	--: is_function(command.accesslog, { Place }, { OfSlServe })
	function command.daemon() return made({ "--daemon" }, {}) end
	--: is_function(command.daemon, {  }, { OfSlServe })
	function command.daemon_postexec(value) return made({ "--daemon-postexec", words.text(value) }, {  }) end
	--: is_function(command.daemon_postexec, { String }, { OfSlServe })
	function command.errorlog(value) return made({ "--errorlog", value.path }, { value }) end
	--: is_function(command.errorlog, { Place }, { OfSlServe })
	function command.port(value) return made({ "--port", words.text(value) }, {  }) end
	--: is_function(command.port, { String }, { OfSlServe })
	function command.address(value) return made({ "--address", words.text(value) }, {  }) end
	--: is_function(command.address, { String }, { OfSlServe })
	function command.prefix(value) return made({ "--prefix", words.text(value) }, {  }) end
	--: is_function(command.prefix, { String }, { OfSlServe })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfSlServe })
	function command.pid_file(value) return made({ "--pid-file", value.path }, { value }) end
	--: is_function(command.pid_file, { Place }, { OfSlServe })
	function command.port_file(value) return made({ "--port-file", value.path }, { value }) end
	--: is_function(command.port_file, { Place }, { OfSlServe })
	function command.templates(value) return made({ "--templates", words.text(value) }, {  }) end
	--: is_function(command.templates, { String }, { OfSlServe })
	function command.style(value) return made({ "--style", words.text(value) }, {  }) end
	--: is_function(command.style, { String }, { OfSlServe })
	function command.ipv6() return made({ "--ipv6" }, {}) end
	--: is_function(command.ipv6, {  }, { OfSlServe })
	function command.certificate(value) return made({ "--certificate", value.path }, { value }) end
	--: is_function(command.certificate, { Place }, { OfSlServe })
	M.serve = command
end

--: OfSlShelve = { is = "sl shelve", words = List(String), places = List(Place) }
--: extends(OfSlShelve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl shelve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlShelve })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "shelve" }, list)
	 end
	--: is_function(command.call, { List(OfSlShelve) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlShelve })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlShelve })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlShelve })
	function command.addremove() return made({ "--addremove" }, {}) end
	--: is_function(command.addremove, {  }, { OfSlShelve })
	function command.unknown() return made({ "--unknown" }, {}) end
	--: is_function(command.unknown, {  }, { OfSlShelve })
	function command.cleanup() return made({ "--cleanup" }, {}) end
	--: is_function(command.cleanup, {  }, { OfSlShelve })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlShelve })
	function command.delete() return made({ "--delete" }, {}) end
	--: is_function(command.delete, {  }, { OfSlShelve })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfSlShelve })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfSlShelve })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSlShelve })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfSlShelve })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfSlShelve })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfSlShelve })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfSlShelve })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlShelve })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlShelve })
	M.shelve = command
end

--: OfSlShow = { is = "sl show", words = List(String), places = List(Place) }
--: extends(OfSlShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl show", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlShow })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "show" }, list)
	 end
	--: is_function(command.call, { List(OfSlShow) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlShow })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlShow })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlShow })
	function command.nodates() return made({ "--nodates" }, {}) end
	--: is_function(command.nodates, {  }, { OfSlShow })
	function command.noprefix() return made({ "--noprefix" }, {}) end
	--: is_function(command.noprefix, {  }, { OfSlShow })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfSlShow })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfSlShow })
	function command.unified(value) return made({ "--unified", words.text(value) }, {  }) end
	--: is_function(command.unified, { String }, { OfSlShow })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfSlShow })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfSlShow })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfSlShow })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfSlShow })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfSlShow })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlShow })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlShow })
	M.show = command
end

--: OfSlSmartlog = { is = "sl smartlog", words = List(String), places = List(Place) }
--: extends(OfSlSmartlog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl smartlog", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSmartlog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "smartlog" }, list)
	 end
	--: is_function(command.call, { List(OfSlSmartlog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSmartlog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSmartlog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSmartlog })
	function command.master(value) return made({ "--master", words.text(value) }, {  }) end
	--: is_function(command.master, { String }, { OfSlSmartlog })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlSmartlog })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfSlSmartlog })
	function command.commit_info() return made({ "--commit-info" }, {}) end
	--: is_function(command.commit_info, {  }, { OfSlSmartlog })
	function command.patch() return made({ "--patch" }, {}) end
	--: is_function(command.patch, {  }, { OfSlSmartlog })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfSlSmartlog })
	function command.no_merges() return made({ "--no-merges" }, {}) end
	--: is_function(command.no_merges, {  }, { OfSlSmartlog })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfSlSmartlog })
	function command.graph() return made({ "--graph" }, {}) end
	--: is_function(command.graph, {  }, { OfSlSmartlog })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfSlSmartlog })
	M.smartlog = command
end

--: OfSlSparse = { is = "sl sparse", words = List(String), places = List(Place) }
--: extends(OfSlSparse, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparse })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparse) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparse })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparse })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparse })
	M.sparse = command
end

--: OfSlSparseClear = { is = "sl sparse clear", words = List(String), places = List(Place) }
--: extends(OfSlSparseClear, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse clear", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseClear })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "clear" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseClear) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseClear })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseClear })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseClear })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlSparseClear })
	M.sparse_clear = command
end

--: OfSlSparseDisable = { is = "sl sparse disable", words = List(String), places = List(Place) }
--: extends(OfSlSparseDisable, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse disable", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseDisable })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "disable" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseDisable) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseDisable })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseDisable })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseDisable })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlSparseDisable })
	M.sparse_disable = command
end

--: OfSlSparseEnable = { is = "sl sparse enable", words = List(String), places = List(Place) }
--: extends(OfSlSparseEnable, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse enable", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseEnable })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "enable" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseEnable) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseEnable })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseEnable })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseEnable })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlSparseEnable })
	M.sparse_enable = command
end

--: OfSlSparseExclude = { is = "sl sparse exclude", words = List(String), places = List(Place) }
--: extends(OfSlSparseExclude, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse exclude", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseExclude })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "exclude" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseExclude) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseExclude })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseExclude })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseExclude })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlSparseExclude })
	M.sparse_exclude = command
end

--: OfSlSparseExplain = { is = "sl sparse explain", words = List(String), places = List(Place) }
--: extends(OfSlSparseExplain, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse explain", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseExplain })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "explain" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseExplain) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseExplain })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseExplain })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseExplain })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlSparseExplain })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfSlSparseExplain })
	M.sparse_explain = command
end

--: OfSlSparseFiles = { is = "sl sparse files", words = List(String), places = List(Place) }
--: extends(OfSlSparseFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse files", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseFiles })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "files" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseFiles) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseFiles })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseFiles })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseFiles })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlSparseFiles })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfSlSparseFiles })
	M.sparse_files = command
end

--: OfSlSparseImportrules = { is = "sl sparse importrules", words = List(String), places = List(Place) }
--: extends(OfSlSparseImportrules, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse importrules", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseImportrules })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "importrules" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseImportrules) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseImportrules })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseImportrules })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseImportrules })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlSparseImportrules })
	M.sparse_importrules = command
end

--: OfSlSparseInclude = { is = "sl sparse include", words = List(String), places = List(Place) }
--: extends(OfSlSparseInclude, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse include", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseInclude })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "include" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseInclude) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseInclude })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseInclude })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseInclude })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlSparseInclude })
	M.sparse_include = command
end

--: OfSlSparseList = { is = "sl sparse list", words = List(String), places = List(Place) }
--: extends(OfSlSparseList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "list" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseList })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlSparseList })
	function command.with_field(value) return made({ "--with-field", words.text(value) }, {  }) end
	--: is_function(command.with_field, { String }, { OfSlSparseList })
	function command.without_field() return made({ "--without-field" }, {}) end
	--: is_function(command.without_field, {  }, { OfSlSparseList })
	function command.filter(value) return made({ "--filter", words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfSlSparseList })
	function command.contains_file(value) return made({ "--contains-file", value.path }, { value }) end
	--: is_function(command.contains_file, { Place }, { OfSlSparseList })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfSlSparseList })
	M.sparse_list = command
end

--: OfSlSparseMake = { is = "sl sparse make", words = List(String), places = List(Place) }
--: extends(OfSlSparseMake, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse make", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseMake })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "make" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseMake) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseMake })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseMake })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseMake })
	M.sparse_make = command
end

--: OfSlSparseRefresh = { is = "sl sparse refresh", words = List(String), places = List(Place) }
--: extends(OfSlSparseRefresh, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse refresh", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseRefresh })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "refresh" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseRefresh) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseRefresh })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseRefresh })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseRefresh })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlSparseRefresh })
	M.sparse_refresh = command
end

--: OfSlSparseReset = { is = "sl sparse reset", words = List(String), places = List(Place) }
--: extends(OfSlSparseReset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse reset", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseReset })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "reset" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseReset) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseReset })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseReset })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseReset })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlSparseReset })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfSlSparseReset })
	M.sparse_reset = command
end

--: OfSlSparseShow = { is = "sl sparse show", words = List(String), places = List(Place) }
--: extends(OfSlSparseShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse show", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseShow })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "show" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseShow) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseShow })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseShow })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseShow })
	function command.template(value) return made({ "--template", words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfSlSparseShow })
	M.sparse_show = command
end

--: OfSlSparseSwitch = { is = "sl sparse switch", words = List(String), places = List(Place) }
--: extends(OfSlSparseSwitch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse switch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseSwitch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "switch" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseSwitch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseSwitch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseSwitch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseSwitch })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlSparseSwitch })
	M.sparse_switch = command
end

--: OfSlSparseUnexclude = { is = "sl sparse unexclude", words = List(String), places = List(Place) }
--: extends(OfSlSparseUnexclude, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse unexclude", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseUnexclude })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "unexclude" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseUnexclude) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseUnexclude })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseUnexclude })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseUnexclude })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlSparseUnexclude })
	M.sparse_unexclude = command
end

--: OfSlSparseUninclude = { is = "sl sparse uninclude", words = List(String), places = List(Place) }
--: extends(OfSlSparseUninclude, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl sparse uninclude", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSparseUninclude })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "sparse", "uninclude" }, list)
	 end
	--: is_function(command.call, { List(OfSlSparseUninclude) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSparseUninclude })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSparseUninclude })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSparseUninclude })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlSparseUninclude })
	M.sparse_uninclude = command
end

--: OfSlSplit = { is = "sl split", words = List(String), places = List(Place) }
--: extends(OfSlSplit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl split", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSplit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "split" }, list)
	 end
	--: is_function(command.call, { List(OfSlSplit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSplit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSplit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSplit })
	function command.rev(value, value_2, value_3, value_4) return made({ "--rev", words.text(value), words.text(value_2), words.text(value_3), words.text(value_4) }, {  }) end
	--: is_function(command.rev, { String, String, String, String }, { OfSlSplit })
	function command.no_rebase() return made({ "--no-rebase" }, {}) end
	--: is_function(command.no_rebase, {  }, { OfSlSplit })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSlSplit })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfSlSplit })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlSplit })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfSlSplit })
	M.split = command
end

--: OfSlStatus = { is = "sl status", words = List(String), places = List(Place) }
--: extends(OfSlStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl status", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlStatus })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "status" }, list)
	 end
	--: is_function(command.call, { List(OfSlStatus) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlStatus })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlStatus })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlStatus })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfSlStatus })
	function command.modified() return made({ "--modified" }, {}) end
	--: is_function(command.modified, {  }, { OfSlStatus })
	function command.added() return made({ "--added" }, {}) end
	--: is_function(command.added, {  }, { OfSlStatus })
	function command.removed() return made({ "--removed" }, {}) end
	--: is_function(command.removed, {  }, { OfSlStatus })
	function command.deleted() return made({ "--deleted" }, {}) end
	--: is_function(command.deleted, {  }, { OfSlStatus })
	function command.clean() return made({ "--clean" }, {}) end
	--: is_function(command.clean, {  }, { OfSlStatus })
	function command.unknown() return made({ "--unknown" }, {}) end
	--: is_function(command.unknown, {  }, { OfSlStatus })
	function command.ignored() return made({ "--ignored" }, {}) end
	--: is_function(command.ignored, {  }, { OfSlStatus })
	function command.no_status() return made({ "--no-status" }, {}) end
	--: is_function(command.no_status, {  }, { OfSlStatus })
	function command.copies() return made({ "--copies" }, {}) end
	--: is_function(command.copies, {  }, { OfSlStatus })
	function command.print0() return made({ "--print0" }, {}) end
	--: is_function(command.print0, {  }, { OfSlStatus })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlStatus })
	function command.change(value) return made({ "--change", words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfSlStatus })
	function command.root_relative() return made({ "--root-relative" }, {}) end
	--: is_function(command.root_relative, {  }, { OfSlStatus })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlStatus })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlStatus })
	M.status = command
end

--: OfSlSubtree = { is = "sl subtree", words = List(String), places = List(Place) }
--: extends(OfSlSubtree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl subtree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSubtree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "subtree" }, list)
	 end
	--: is_function(command.call, { List(OfSlSubtree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSubtree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSubtree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSubtree })
	M.subtree = command
end

--: OfSlSubtreeDiff = { is = "sl subtree diff", words = List(String), places = List(Place) }
--: extends(OfSlSubtreeDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl subtree diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSubtreeDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "subtree", "diff" }, list)
	 end
	--: is_function(command.call, { List(OfSlSubtreeDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSubtreeDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSubtreeDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSubtreeDiff })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlSubtreeDiff })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfSlSubtreeDiff })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfSlSubtreeDiff })
	function command.binary() return made({ "--binary" }, {}) end
	--: is_function(command.binary, {  }, { OfSlSubtreeDiff })
	function command.nodates() return made({ "--nodates" }, {}) end
	--: is_function(command.nodates, {  }, { OfSlSubtreeDiff })
	function command.noprefix() return made({ "--noprefix" }, {}) end
	--: is_function(command.noprefix, {  }, { OfSlSubtreeDiff })
	function command.show_function() return made({ "--show-function" }, {}) end
	--: is_function(command.show_function, {  }, { OfSlSubtreeDiff })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfSlSubtreeDiff })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfSlSubtreeDiff })
	function command.ignore_space_change() return made({ "--ignore-space-change" }, {}) end
	--: is_function(command.ignore_space_change, {  }, { OfSlSubtreeDiff })
	function command.ignore_blank_lines() return made({ "--ignore-blank-lines" }, {}) end
	--: is_function(command.ignore_blank_lines, {  }, { OfSlSubtreeDiff })
	function command.ignore_space_at_eol() return made({ "--ignore-space-at-eol" }, {}) end
	--: is_function(command.ignore_space_at_eol, {  }, { OfSlSubtreeDiff })
	function command.unified(value) return made({ "--unified", words.number(value) }, {  }) end
	--: is_function(command.unified, { Number }, { OfSlSubtreeDiff })
	function command.stat() return made({ "--stat" }, {}) end
	--: is_function(command.stat, {  }, { OfSlSubtreeDiff })
	function command.root(value) return made({ "--root", value.path }, { value }) end
	--: is_function(command.root, { Place }, { OfSlSubtreeDiff })
	function command.only_files_in_revs() return made({ "--only-files-in-revs" }, {}) end
	--: is_function(command.only_files_in_revs, {  }, { OfSlSubtreeDiff })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlSubtreeDiff })
	function command.exclude() return made({ "--exclude" }, {}) end
	--: is_function(command.exclude, {  }, { OfSlSubtreeDiff })
	function command.from_path(value) return made({ "--from-path", value.path }, { value }) end
	--: is_function(command.from_path, { Place }, { OfSlSubtreeDiff })
	function command.to_path(value) return made({ "--to-path", value.path }, { value }) end
	--: is_function(command.to_path, { Place }, { OfSlSubtreeDiff })
	M.subtree_diff = command
end

--: OfSlSubtreeGraft = { is = "sl subtree graft", words = List(String), places = List(Place) }
--: extends(OfSlSubtreeGraft, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl subtree graft", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSubtreeGraft })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "subtree", "graft" }, list)
	 end
	--: is_function(command.call, { List(OfSlSubtreeGraft) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSubtreeGraft })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSubtreeGraft })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSubtreeGraft })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlSubtreeGraft })
	function command.continue() return made({ "--continue" }, {}) end
	--: is_function(command.continue, {  }, { OfSlSubtreeGraft })
	function command.abort() return made({ "--abort" }, {}) end
	--: is_function(command.abort, {  }, { OfSlSubtreeGraft })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfSlSubtreeGraft })
	function command.log() return made({ "--log" }, {}) end
	--: is_function(command.log, {  }, { OfSlSubtreeGraft })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlSubtreeGraft })
	function command.currentdate() return made({ "--currentdate" }, {}) end
	--: is_function(command.currentdate, {  }, { OfSlSubtreeGraft })
	function command.currentuser() return made({ "--currentuser" }, {}) end
	--: is_function(command.currentuser, {  }, { OfSlSubtreeGraft })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSlSubtreeGraft })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfSlSubtreeGraft })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlSubtreeGraft })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfSlSubtreeGraft })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfSlSubtreeGraft })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfSlSubtreeGraft })
	function command.from_path(value) return made({ "--from-path", value.path }, { value }) end
	--: is_function(command.from_path, { Place }, { OfSlSubtreeGraft })
	function command.to_path(value) return made({ "--to-path", value.path }, { value }) end
	--: is_function(command.to_path, { Place }, { OfSlSubtreeGraft })
	M.subtree_graft = command
end

--: OfSlSubtreeImport = { is = "sl subtree import", words = List(String), places = List(Place) }
--: extends(OfSlSubtreeImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl subtree import", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSubtreeImport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "subtree", "import" }, list)
	 end
	--: is_function(command.call, { List(OfSlSubtreeImport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSubtreeImport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSubtreeImport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSubtreeImport })
	function command.url(value) return made({ "--url", words.text(value) }, {  }) end
	--: is_function(command.url, { String }, { OfSlSubtreeImport })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlSubtreeImport })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlSubtreeImport })
	function command.from_path(value) return made({ "--from-path", value.path }, { value }) end
	--: is_function(command.from_path, { Place }, { OfSlSubtreeImport })
	function command.to_path(value) return made({ "--to-path", value.path }, { value }) end
	--: is_function(command.to_path, { Place }, { OfSlSubtreeImport })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSlSubtreeImport })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfSlSubtreeImport })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlSubtreeImport })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfSlSubtreeImport })
	M.subtree_import = command
end

--: OfSlSubtreeInspect = { is = "sl subtree inspect", words = List(String), places = List(Place) }
--: extends(OfSlSubtreeInspect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl subtree inspect", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSubtreeInspect })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "subtree", "inspect" }, list)
	 end
	--: is_function(command.call, { List(OfSlSubtreeInspect) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSubtreeInspect })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSubtreeInspect })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSubtreeInspect })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlSubtreeInspect })
	M.subtree_inspect = command
end

--: OfSlSubtreeMerge = { is = "sl subtree merge", words = List(String), places = List(Place) }
--: extends(OfSlSubtreeMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl subtree merge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSubtreeMerge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "subtree", "merge" }, list)
	 end
	--: is_function(command.call, { List(OfSlSubtreeMerge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSubtreeMerge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSubtreeMerge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSubtreeMerge })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlSubtreeMerge })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfSlSubtreeMerge })
	function command.from_path(value) return made({ "--from-path", value.path }, { value }) end
	--: is_function(command.from_path, { Place }, { OfSlSubtreeMerge })
	function command.to_path(value) return made({ "--to-path", value.path }, { value }) end
	--: is_function(command.to_path, { Place }, { OfSlSubtreeMerge })
	M.subtree_merge = command
end

--: OfSlSubtreePrefetch = { is = "sl subtree prefetch", words = List(String), places = List(Place) }
--: extends(OfSlSubtreePrefetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl subtree prefetch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSubtreePrefetch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "subtree", "prefetch" }, list)
	 end
	--: is_function(command.call, { List(OfSlSubtreePrefetch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSubtreePrefetch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSubtreePrefetch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSubtreePrefetch })
	function command.url(value) return made({ "--url", words.text(value) }, {  }) end
	--: is_function(command.url, { String }, { OfSlSubtreePrefetch })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlSubtreePrefetch })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlSubtreePrefetch })
	M.subtree_prefetch = command
end

--: OfSlSummary = { is = "sl summary", words = List(String), places = List(Place) }
--: extends(OfSlSummary, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl summary", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlSummary })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "summary" }, list)
	 end
	--: is_function(command.call, { List(OfSlSummary) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlSummary })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlSummary })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlSummary })
	function command.remote() return made({ "--remote" }, {}) end
	--: is_function(command.remote, {  }, { OfSlSummary })
	M.summary = command
end

--: OfSlTag = { is = "sl tag", words = List(String), places = List(Place) }
--: extends(OfSlTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl tag", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlTag })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "tag" }, list)
	 end
	--: is_function(command.call, { List(OfSlTag) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlTag })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlTag })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlTag })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlTag })
	function command.local_() return made({ "--local" }, {}) end
	--: is_function(command.local_, {  }, { OfSlTag })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlTag })
	function command.remove() return made({ "--remove" }, {}) end
	--: is_function(command.remove, {  }, { OfSlTag })
	function command.edit() return made({ "--edit" }, {}) end
	--: is_function(command.edit, {  }, { OfSlTag })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfSlTag })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfSlTag })
	function command.user(value) return made({ "--user", words.text(value) }, {  }) end
	--: is_function(command.user, { String }, { OfSlTag })
	M.tag = command
end

--: OfSlUnbundle = { is = "sl unbundle", words = List(String), places = List(Place) }
--: extends(OfSlUnbundle, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl unbundle", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlUnbundle })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "unbundle" }, list)
	 end
	--: is_function(command.call, { List(OfSlUnbundle) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlUnbundle })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlUnbundle })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlUnbundle })
	function command.update() return made({ "--update" }, {}) end
	--: is_function(command.update, {  }, { OfSlUnbundle })
	M.unbundle = command
end

--: OfSlUncommit = { is = "sl uncommit", words = List(String), places = List(Place) }
--: extends(OfSlUncommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl uncommit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlUncommit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "uncommit" }, list)
	 end
	--: is_function(command.call, { List(OfSlUncommit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlUncommit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlUncommit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlUncommit })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfSlUncommit })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlUncommit })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlUncommit })
	M.uncommit = command
end

--: OfSlUncopy = { is = "sl uncopy", words = List(String), places = List(Place) }
--: extends(OfSlUncopy, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl uncopy", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlUncopy })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "uncopy" }, list)
	 end
	--: is_function(command.call, { List(OfSlUncopy) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlUncopy })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlUncopy })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlUncopy })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfSlUncopy })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfSlUncopy })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfSlUncopy })
	M.uncopy = command
end

--: OfSlUndo = { is = "sl undo", words = List(String), places = List(Place) }
--: extends(OfSlUndo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl undo", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlUndo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "undo" }, list)
	 end
	--: is_function(command.call, { List(OfSlUndo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlUndo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlUndo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlUndo })
	function command.absolute() return made({ "--absolute" }, {}) end
	--: is_function(command.absolute, {  }, { OfSlUndo })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfSlUndo })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfSlUndo })
	function command.step(value) return made({ "--step", words.text(value) }, {  }) end
	--: is_function(command.step, { String }, { OfSlUndo })
	function command.preview() return made({ "--preview" }, {}) end
	--: is_function(command.preview, {  }, { OfSlUndo })
	M.undo = command
end

--: OfSlUnhide = { is = "sl unhide", words = List(String), places = List(Place) }
--: extends(OfSlUnhide, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl unhide", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlUnhide })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "unhide" }, list)
	 end
	--: is_function(command.call, { List(OfSlUnhide) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlUnhide })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlUnhide })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlUnhide })
	function command.rev(value) return made({ "--rev", words.text(value) }, {  }) end
	--: is_function(command.rev, { String }, { OfSlUnhide })
	M.unhide = command
end

--: OfSlUnshelve = { is = "sl unshelve", words = List(String), places = List(Place) }
--: extends(OfSlUnshelve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl unshelve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlUnshelve })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "unshelve" }, list)
	 end
	--: is_function(command.call, { List(OfSlUnshelve) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlUnshelve })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlUnshelve })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlUnshelve })
	function command.abort() return made({ "--abort" }, {}) end
	--: is_function(command.abort, {  }, { OfSlUnshelve })
	function command.continue() return made({ "--continue" }, {}) end
	--: is_function(command.continue, {  }, { OfSlUnshelve })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfSlUnshelve })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfSlUnshelve })
	function command.tool(value) return made({ "--tool", words.text(value) }, {  }) end
	--: is_function(command.tool, { String }, { OfSlUnshelve })
	M.unshelve = command
end

--: OfSlVerify = { is = "sl verify", words = List(String), places = List(Place) }
--: extends(OfSlVerify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl verify", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlVerify })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "verify" }, list)
	 end
	--: is_function(command.call, { List(OfSlVerify) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlVerify })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlVerify })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlVerify })
	function command.dag() return made({ "--dag" }, {}) end
	--: is_function(command.dag, {  }, { OfSlVerify })
	M.verify = command
end

--: OfSlVerifyremotefilelog = { is = "sl verifyremotefilelog", words = List(String), places = List(Place) }
--: extends(OfSlVerifyremotefilelog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl verifyremotefilelog", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlVerifyremotefilelog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "verifyremotefilelog" }, list)
	 end
	--: is_function(command.call, { List(OfSlVerifyremotefilelog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlVerifyremotefilelog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlVerifyremotefilelog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlVerifyremotefilelog })
	function command.decompress() return made({ "--decompress" }, {}) end
	--: is_function(command.decompress, {  }, { OfSlVerifyremotefilelog })
	M.verifyremotefilelog = command
end

--: OfSlWeb = { is = "sl web", words = List(String), places = List(Place) }
--: extends(OfSlWeb, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sl web", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSlWeb })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sl", { "web" }, list)
	 end
	--: is_function(command.call, { List(OfSlWeb) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSlWeb })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSlWeb })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSlWeb })
	function command.app() return made({ "--app" }, {}) end
	--: is_function(command.app, {  }, { OfSlWeb })
	function command.port() return made({ "--port" }, {}) end
	--: is_function(command.port, {  }, { OfSlWeb })
	function command.json() return made({ "--json" }, {}) end
	--: is_function(command.json, {  }, { OfSlWeb })
	function command.open() return made({ "--open" }, {}) end
	--: is_function(command.open, {  }, { OfSlWeb })
	function command.foreground() return made({ "--foreground" }, {}) end
	--: is_function(command.foreground, {  }, { OfSlWeb })
	function command.kill() return made({ "--kill" }, {}) end
	--: is_function(command.kill, {  }, { OfSlWeb })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSlWeb })
	function command.app_() return made({ "--app" }, {}) end
	--: is_function(command.app_, {  }, { OfSlWeb })
	M.web = command
end

return M
