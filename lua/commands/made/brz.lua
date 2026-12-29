-- Made by lua/commands/from_manuals/typed.lua from 97 sources, brz add.help to brz zsh-completion.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfBrz = { is = "brz", words = List(String), places = List(Place) }
--: extends(OfBrz, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrz })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", {  }, list)
	 end
	--: is_function(command.call, { List(OfBrz) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrz })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrz })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrz })
	M.itself = command
end

--: OfBrzAdd = { is = "brz add", words = List(String), places = List(Place) }
--: extends(OfBrzAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "add" }, list)
	 end
	--: is_function(command.call, { List(OfBrzAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzAdd })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfBrzAdd })
	function command.file_ids_from(value) return made({ "--file-ids-from=" .. words.text(value) }, {  }) end
	--: is_function(command.file_ids_from, { String }, { OfBrzAdd })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzAdd })
	function command.no_recurse() return made({ "--no-recurse" }, {}) end
	--: is_function(command.no_recurse, {  }, { OfBrzAdd })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzAdd })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzAdd })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzAdd })
	M.add = command
end

--: OfBrzAlias = { is = "brz alias", words = List(String), places = List(Place) }
--: extends(OfBrzAlias, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz alias", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzAlias })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "alias" }, list)
	 end
	--: is_function(command.call, { List(OfBrzAlias) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzAlias })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzAlias })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzAlias })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzAlias })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzAlias })
	function command.remove() return made({ "--remove" }, {}) end
	--: is_function(command.remove, {  }, { OfBrzAlias })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzAlias })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzAlias })
	M.alias = command
end

--: OfBrzAnnotate = { is = "brz annotate", words = List(String), places = List(Place) }
--: extends(OfBrzAnnotate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz annotate", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzAnnotate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "annotate" }, list)
	 end
	--: is_function(command.call, { List(OfBrzAnnotate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzAnnotate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzAnnotate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzAnnotate })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfBrzAnnotate })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzAnnotate })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzAnnotate })
	function command.long() return made({ "--long" }, {}) end
	--: is_function(command.long, {  }, { OfBrzAnnotate })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzAnnotate })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzAnnotate })
	function command.show_ids() return made({ "--show-ids" }, {}) end
	--: is_function(command.show_ids, {  }, { OfBrzAnnotate })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzAnnotate })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzAnnotate })
	M.annotate = command
end

--: OfBrzBashCompletion = { is = "brz bash-completion", words = List(String), places = List(Place) }
--: extends(OfBrzBashCompletion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz bash-completion", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzBashCompletion })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "bash-completion" }, list)
	 end
	--: is_function(command.call, { List(OfBrzBashCompletion) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzBashCompletion })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzBashCompletion })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzBashCompletion })
	function command.function_name(value) return made({ "--function-name=" .. words.text(value) }, {  }) end
	--: is_function(command.function_name, { String }, { OfBrzBashCompletion })
	function command.function_only() return made({ "--function-only" }, {}) end
	--: is_function(command.function_only, {  }, { OfBrzBashCompletion })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzBashCompletion })
	function command.plugin(value) return made({ "--plugin=" .. words.text(value) }, {  }) end
	--: is_function(command.plugin, { String }, { OfBrzBashCompletion })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzBashCompletion })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzBashCompletion })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzBashCompletion })
	M.bash_completion = command
end

--: OfBrzBind = { is = "brz bind", words = List(String), places = List(Place) }
--: extends(OfBrzBind, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz bind", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzBind })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "bind" }, list)
	 end
	--: is_function(command.call, { List(OfBrzBind) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzBind })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzBind })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzBind })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzBind })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzBind })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzBind })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzBind })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzBind })
	M.bind = command
end

--: OfBrzBisect = { is = "brz bisect", words = List(String), places = List(Place) }
--: extends(OfBrzBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz bisect", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzBisect })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "bisect" }, list)
	 end
	--: is_function(command.call, { List(OfBrzBisect) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzBisect })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzBisect })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzBisect })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzBisect })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzBisect })
	function command.output(value) return made({ "--output=" .. words.text(value) }, {  }) end
	--: is_function(command.output, { String }, { OfBrzBisect })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzBisect })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzBisect })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzBisect })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzBisect })
	M.bisect = command
end

--: OfBrzBisectBisect = { is = "brz bisect bisect", words = List(String), places = List(Place) }
--: extends(OfBrzBisectBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz bisect bisect", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzBisectBisect })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "bisect", "bisect" }, list)
	 end
	--: is_function(command.call, { List(OfBrzBisectBisect) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzBisectBisect })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzBisectBisect })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzBisectBisect })
	function command.r(value) return made({ "-r", words.text(value) }, {  }) end
	--: is_function(command.r, { String }, { OfBrzBisectBisect })
	function command.o(value) return made({ "-o", value.path }, { value }) end
	--: is_function(command.o, { Place }, { OfBrzBisectBisect })
	M.bisect_bisect = command
end

--: OfBrzBranch = { is = "brz branch", words = List(String), places = List(Place) }
--: extends(OfBrzBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz branch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzBranch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "branch" }, list)
	 end
	--: is_function(command.call, { List(OfBrzBranch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzBranch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzBranch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzBranch })
	function command.bind() return made({ "--bind" }, {}) end
	--: is_function(command.bind, {  }, { OfBrzBranch })
	function command.colocated_branch(value) return made({ "--colocated-branch=" .. words.text(value) }, {  }) end
	--: is_function(command.colocated_branch, { String }, { OfBrzBranch })
	function command.files_from(value) return made({ "--files-from=" .. words.text(value) }, {  }) end
	--: is_function(command.files_from, { String }, { OfBrzBranch })
	function command.hardlink() return made({ "--hardlink" }, {}) end
	--: is_function(command.hardlink, {  }, { OfBrzBranch })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzBranch })
	function command.no_recurse_nested() return made({ "--no-recurse-nested" }, {}) end
	--: is_function(command.no_recurse_nested, {  }, { OfBrzBranch })
	function command.no_tree() return made({ "--no-tree" }, {}) end
	--: is_function(command.no_tree, {  }, { OfBrzBranch })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzBranch })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzBranch })
	function command.stacked() return made({ "--stacked" }, {}) end
	--: is_function(command.stacked, {  }, { OfBrzBranch })
	function command.standalone() return made({ "--standalone" }, {}) end
	--: is_function(command.standalone, {  }, { OfBrzBranch })
	function command.switch() return made({ "--switch" }, {}) end
	--: is_function(command.switch, {  }, { OfBrzBranch })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzBranch })
	function command.use_existing_dir() return made({ "--use-existing-dir" }, {}) end
	--: is_function(command.use_existing_dir, {  }, { OfBrzBranch })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzBranch })
	M.branch = command
end

--: OfBrzBreakLock = { is = "brz break-lock", words = List(String), places = List(Place) }
--: extends(OfBrzBreakLock, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz break-lock", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzBreakLock })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "break-lock" }, list)
	 end
	--: is_function(command.call, { List(OfBrzBreakLock) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzBreakLock })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzBreakLock })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzBreakLock })
	function command.config() return made({ "--config" }, {}) end
	--: is_function(command.config, {  }, { OfBrzBreakLock })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfBrzBreakLock })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzBreakLock })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzBreakLock })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzBreakLock })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzBreakLock })
	M.break_lock = command
end

--: OfBrzCat = { is = "brz cat", words = List(String), places = List(Place) }
--: extends(OfBrzCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz cat", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzCat })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "cat" }, list)
	 end
	--: is_function(command.call, { List(OfBrzCat) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzCat })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzCat })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzCat })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzCat })
	function command.filters() return made({ "--filters" }, {}) end
	--: is_function(command.filters, {  }, { OfBrzCat })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzCat })
	function command.name_from_revision() return made({ "--name-from-revision" }, {}) end
	--: is_function(command.name_from_revision, {  }, { OfBrzCat })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzCat })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzCat })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzCat })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzCat })
	M.cat = command
end

--: OfBrzCheck = { is = "brz check", words = List(String), places = List(Place) }
--: extends(OfBrzCheck, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz check", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzCheck })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "check" }, list)
	 end
	--: is_function(command.call, { List(OfBrzCheck) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzCheck })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzCheck })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzCheck })
	function command.branch() return made({ "--branch" }, {}) end
	--: is_function(command.branch, {  }, { OfBrzCheck })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzCheck })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzCheck })
	function command.repo() return made({ "--repo" }, {}) end
	--: is_function(command.repo, {  }, { OfBrzCheck })
	function command.tree() return made({ "--tree" }, {}) end
	--: is_function(command.tree, {  }, { OfBrzCheck })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzCheck })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzCheck })
	M.check = command
end

--: OfBrzCheckout = { is = "brz checkout", words = List(String), places = List(Place) }
--: extends(OfBrzCheckout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz checkout", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzCheckout })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "checkout" }, list)
	 end
	--: is_function(command.call, { List(OfBrzCheckout) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzCheckout })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzCheckout })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzCheckout })
	function command.files_from(value) return made({ "--files-from=" .. words.text(value) }, {  }) end
	--: is_function(command.files_from, { String }, { OfBrzCheckout })
	function command.hardlink() return made({ "--hardlink" }, {}) end
	--: is_function(command.hardlink, {  }, { OfBrzCheckout })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzCheckout })
	function command.lightweight() return made({ "--lightweight" }, {}) end
	--: is_function(command.lightweight, {  }, { OfBrzCheckout })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzCheckout })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzCheckout })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzCheckout })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzCheckout })
	M.checkout = command
end

--: OfBrzCleanTree = { is = "brz clean-tree", words = List(String), places = List(Place) }
--: extends(OfBrzCleanTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz clean-tree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzCleanTree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "clean-tree" }, list)
	 end
	--: is_function(command.call, { List(OfBrzCleanTree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzCleanTree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzCleanTree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzCleanTree })
	function command.detritus() return made({ "--detritus" }, {}) end
	--: is_function(command.detritus, {  }, { OfBrzCleanTree })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzCleanTree })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfBrzCleanTree })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfBrzCleanTree })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzCleanTree })
	function command.ignored() return made({ "--ignored" }, {}) end
	--: is_function(command.ignored, {  }, { OfBrzCleanTree })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzCleanTree })
	function command.unknown() return made({ "--unknown" }, {}) end
	--: is_function(command.unknown, {  }, { OfBrzCleanTree })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzCleanTree })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzCleanTree })
	M.clean_tree = command
end

--: OfBrzClone = { is = "brz clone", words = List(String), places = List(Place) }
--: extends(OfBrzClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz clone", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzClone })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "clone" }, list)
	 end
	--: is_function(command.call, { List(OfBrzClone) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzClone })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzClone })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzClone })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzClone })
	function command.no_recurse_nested() return made({ "--no-recurse-nested" }, {}) end
	--: is_function(command.no_recurse_nested, {  }, { OfBrzClone })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzClone })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzClone })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzClone })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzClone })
	M.clone = command
end

--: OfBrzCommit = { is = "brz commit", words = List(String), places = List(Place) }
--: extends(OfBrzCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz commit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzCommit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "commit" }, list)
	 end
	--: is_function(command.call, { List(OfBrzCommit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzCommit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzCommit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzCommit })
	function command.author(value) return made({ "--author=" .. words.text(value) }, {  }) end
	--: is_function(command.author, { String }, { OfBrzCommit })
	function command.bugs(value) return made({ "--bugs=" .. words.text(value) }, {  }) end
	--: is_function(command.bugs, { String }, { OfBrzCommit })
	function command.commit_time(value) return made({ "--commit-time=" .. words.text(value) }, {  }) end
	--: is_function(command.commit_time, { String }, { OfBrzCommit })
	function command.exclude(value) return made({ "--exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfBrzCommit })
	function command.file(value) return made({ "--file=" .. words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfBrzCommit })
	function command.fixes(value) return made({ "--fixes=" .. words.text(value) }, {  }) end
	--: is_function(command.fixes, { String }, { OfBrzCommit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzCommit })
	function command.local_() return made({ "--local" }, {}) end
	--: is_function(command.local_, {  }, { OfBrzCommit })
	function command.lossy() return made({ "--lossy" }, {}) end
	--: is_function(command.lossy, {  }, { OfBrzCommit })
	function command.message(value) return made({ "--message=" .. words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfBrzCommit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzCommit })
	function command.show_diff() return made({ "--show-diff" }, {}) end
	--: is_function(command.show_diff, {  }, { OfBrzCommit })
	function command.strict() return made({ "--strict" }, {}) end
	--: is_function(command.strict, {  }, { OfBrzCommit })
	function command.unchanged() return made({ "--unchanged" }, {}) end
	--: is_function(command.unchanged, {  }, { OfBrzCommit })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzCommit })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzCommit })
	M.commit = command
end

--: OfBrzCommitterStatistics = { is = "brz committer-statistics", words = List(String), places = List(Place) }
--: extends(OfBrzCommitterStatistics, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz committer-statistics", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzCommitterStatistics })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "committer-statistics" }, list)
	 end
	--: is_function(command.call, { List(OfBrzCommitterStatistics) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzCommitterStatistics })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzCommitterStatistics })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzCommitterStatistics })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzCommitterStatistics })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzCommitterStatistics })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzCommitterStatistics })
	function command.show_class() return made({ "--show-class" }, {}) end
	--: is_function(command.show_class, {  }, { OfBrzCommitterStatistics })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzCommitterStatistics })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzCommitterStatistics })
	M.committer_statistics = command
end

--: OfBrzConfig = { is = "brz config", words = List(String), places = List(Place) }
--: extends(OfBrzConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz config", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzConfig })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "config" }, list)
	 end
	--: is_function(command.call, { List(OfBrzConfig) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzConfig })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzConfig })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzConfig })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfBrzConfig })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzConfig })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzConfig })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzConfig })
	function command.remove() return made({ "--remove" }, {}) end
	--: is_function(command.remove, {  }, { OfBrzConfig })
	function command.scope(value) return made({ "--scope=" .. words.text(value) }, {  }) end
	--: is_function(command.scope, { String }, { OfBrzConfig })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzConfig })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzConfig })
	M.config = command
end

--: OfBrzConflicts = { is = "brz conflicts", words = List(String), places = List(Place) }
--: extends(OfBrzConflicts, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz conflicts", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzConflicts })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "conflicts" }, list)
	 end
	--: is_function(command.call, { List(OfBrzConflicts) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzConflicts })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzConflicts })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzConflicts })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzConflicts })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzConflicts })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzConflicts })
	function command.text_() return made({ "--text" }, {}) end
	--: is_function(command.text_, {  }, { OfBrzConflicts })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzConflicts })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzConflicts })
	M.conflicts = command
end

--: OfBrzCp = { is = "brz cp", words = List(String), places = List(Place) }
--: extends(OfBrzCp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz cp", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzCp })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "cp" }, list)
	 end
	--: is_function(command.call, { List(OfBrzCp) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzCp })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzCp })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzCp })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzCp })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzCp })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzCp })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzCp })
	M.cp = command
end

--: OfBrzCredits = { is = "brz credits", words = List(String), places = List(Place) }
--: extends(OfBrzCredits, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz credits", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzCredits })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "credits" }, list)
	 end
	--: is_function(command.call, { List(OfBrzCredits) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzCredits })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzCredits })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzCredits })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzCredits })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzCredits })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzCredits })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzCredits })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzCredits })
	M.credits = command
end

--: OfBrzDeleted = { is = "brz deleted", words = List(String), places = List(Place) }
--: extends(OfBrzDeleted, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz deleted", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzDeleted })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "deleted" }, list)
	 end
	--: is_function(command.call, { List(OfBrzDeleted) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzDeleted })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzDeleted })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzDeleted })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzDeleted })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzDeleted })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzDeleted })
	function command.show_ids() return made({ "--show-ids" }, {}) end
	--: is_function(command.show_ids, {  }, { OfBrzDeleted })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzDeleted })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzDeleted })
	M.deleted = command
end

--: OfBrzDiff = { is = "brz diff", words = List(String), places = List(Place) }
--: extends(OfBrzDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "diff" }, list)
	 end
	--: is_function(command.call, { List(OfBrzDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzDiff })
	function command.change(value) return made({ "--change=" .. words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfBrzDiff })
	function command.check_style() return made({ "--check-style" }, {}) end
	--: is_function(command.check_style, {  }, { OfBrzDiff })
	function command.color(value) return made({ "--color=" .. words.text(value) }, {  }) end
	--: is_function(command.color, { String }, { OfBrzDiff })
	function command.context(value) return made({ "--context=" .. words.text(value) }, {  }) end
	--: is_function(command.context, { String }, { OfBrzDiff })
	function command.diff_options(value) return made({ "--diff-options=" .. words.text(value) }, {  }) end
	--: is_function(command.diff_options, { String }, { OfBrzDiff })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfBrzDiff })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzDiff })
	function command.new(value) return made({ "--new=" .. words.text(value) }, {  }) end
	--: is_function(command.new, { String }, { OfBrzDiff })
	function command.old(value) return made({ "--old=" .. words.text(value) }, {  }) end
	--: is_function(command.old, { String }, { OfBrzDiff })
	function command.prefix(value) return made({ "--prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.prefix, { String }, { OfBrzDiff })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzDiff })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzDiff })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzDiff })
	function command.using(value) return made({ "--using=" .. words.text(value) }, {  }) end
	--: is_function(command.using, { String }, { OfBrzDiff })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzDiff })
	M.diff = command
end

--: OfBrzExport = { is = "brz export", words = List(String), places = List(Place) }
--: extends(OfBrzExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz export", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzExport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "export" }, list)
	 end
	--: is_function(command.call, { List(OfBrzExport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzExport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzExport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzExport })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzExport })
	function command.filters() return made({ "--filters" }, {}) end
	--: is_function(command.filters, {  }, { OfBrzExport })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfBrzExport })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzExport })
	function command.per_file_timestamps() return made({ "--per-file-timestamps" }, {}) end
	--: is_function(command.per_file_timestamps, {  }, { OfBrzExport })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzExport })
	function command.recurse_nested() return made({ "--recurse-nested" }, {}) end
	--: is_function(command.recurse_nested, {  }, { OfBrzExport })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzExport })
	function command.root(value) return made({ "--root=" .. words.text(value) }, {  }) end
	--: is_function(command.root, { String }, { OfBrzExport })
	function command.uncommitted() return made({ "--uncommitted" }, {}) end
	--: is_function(command.uncommitted, {  }, { OfBrzExport })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzExport })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzExport })
	M.export = command
end

--: OfBrzFastImport = { is = "brz fast-import", words = List(String), places = List(Place) }
--: extends(OfBrzFastImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz fast-import", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzFastImport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "fast-import" }, list)
	 end
	--: is_function(command.call, { List(OfBrzFastImport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzFastImport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzFastImport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzFastImport })
	function command.autopack(value) return made({ "--autopack=" .. words.text(value) }, {  }) end
	--: is_function(command.autopack, { String }, { OfBrzFastImport })
	function command.checkpoint(value) return made({ "--checkpoint=" .. words.text(value) }, {  }) end
	--: is_function(command.checkpoint, { String }, { OfBrzFastImport })
	function command.count(value) return made({ "--count=" .. words.text(value) }, {  }) end
	--: is_function(command.count, { String }, { OfBrzFastImport })
	function command.export_marks(value) return made({ "--export-marks=" .. words.text(value) }, {  }) end
	--: is_function(command.export_marks, { String }, { OfBrzFastImport })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfBrzFastImport })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzFastImport })
	function command.import_marks(value) return made({ "--import-marks=" .. words.text(value) }, {  }) end
	--: is_function(command.import_marks, { String }, { OfBrzFastImport })
	function command.info(value) return made({ "--info=" .. words.text(value) }, {  }) end
	--: is_function(command.info, { String }, { OfBrzFastImport })
	function command.inv_cache(value) return made({ "--inv-cache=" .. words.text(value) }, {  }) end
	--: is_function(command.inv_cache, { String }, { OfBrzFastImport })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzFastImport })
	function command.trees() return made({ "--trees" }, {}) end
	--: is_function(command.trees, {  }, { OfBrzFastImport })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzFastImport })
	function command.user_map(value) return made({ "--user-map=" .. words.text(value) }, {  }) end
	--: is_function(command.user_map, { String }, { OfBrzFastImport })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzFastImport })
	function command.default() return made({ "--default" }, {}) end
	--: is_function(command.default, {  }, { OfBrzFastImport })
	function command.experimental() return made({ "--experimental" }, {}) end
	--: is_function(command.experimental, {  }, { OfBrzFastImport })
	M.fast_import = command
end

--: OfBrzFindMergeProposal = { is = "brz find-merge-proposal", words = List(String), places = List(Place) }
--: extends(OfBrzFindMergeProposal, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz find-merge-proposal", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzFindMergeProposal })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "find-merge-proposal" }, list)
	 end
	--: is_function(command.call, { List(OfBrzFindMergeProposal) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzFindMergeProposal })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzFindMergeProposal })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzFindMergeProposal })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzFindMergeProposal })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzFindMergeProposal })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzFindMergeProposal })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzFindMergeProposal })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzFindMergeProposal })
	M.find_merge_proposal = command
end

--: OfBrzGitApply = { is = "brz git-apply", words = List(String), places = List(Place) }
--: extends(OfBrzGitApply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz git-apply", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzGitApply })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "git-apply" }, list)
	 end
	--: is_function(command.call, { List(OfBrzGitApply) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzGitApply })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzGitApply })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzGitApply })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfBrzGitApply })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzGitApply })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzGitApply })
	function command.signoff() return made({ "--signoff" }, {}) end
	--: is_function(command.signoff, {  }, { OfBrzGitApply })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzGitApply })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzGitApply })
	M.git_apply = command
end

--: OfBrzGitImport = { is = "brz git-import", words = List(String), places = List(Place) }
--: extends(OfBrzGitImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz git-import", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzGitImport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "git-import" }, list)
	 end
	--: is_function(command.call, { List(OfBrzGitImport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzGitImport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzGitImport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzGitImport })
	function command.colocated() return made({ "--colocated" }, {}) end
	--: is_function(command.colocated, {  }, { OfBrzGitImport })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzGitImport })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzGitImport })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzGitImport })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzGitImport })
	function command.dest_format(value) return made({ "--dest-format=" .. words.text(value) }, {  }) end
	--: is_function(command.dest_format, { String }, { OfBrzGitImport })
	function command._2a() return made({ "--2a" }, {}) end
	--: is_function(command._2a, {  }, { OfBrzGitImport })
	function command.bzr() return made({ "--bzr" }, {}) end
	--: is_function(command.bzr, {  }, { OfBrzGitImport })
	function command.default() return made({ "--default" }, {}) end
	--: is_function(command.default, {  }, { OfBrzGitImport })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfBrzGitImport })
	function command.git_bare() return made({ "--git-bare" }, {}) end
	--: is_function(command.git_bare, {  }, { OfBrzGitImport })
	M.git_import = command
end

--: OfBrzGithubLogin = { is = "brz github-login", words = List(String), places = List(Place) }
--: extends(OfBrzGithubLogin, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz github-login", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzGithubLogin })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "github-login" }, list)
	 end
	--: is_function(command.call, { List(OfBrzGithubLogin) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzGithubLogin })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzGithubLogin })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzGithubLogin })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzGithubLogin })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzGithubLogin })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzGithubLogin })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzGithubLogin })
	M.github_login = command
end

--: OfBrzGitlabLogin = { is = "brz gitlab-login", words = List(String), places = List(Place) }
--: extends(OfBrzGitlabLogin, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz gitlab-login", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzGitlabLogin })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "gitlab-login" }, list)
	 end
	--: is_function(command.call, { List(OfBrzGitlabLogin) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzGitlabLogin })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzGitlabLogin })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzGitlabLogin })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzGitlabLogin })
	function command.name(value) return made({ "--name=" .. words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfBrzGitlabLogin })
	function command.no_check() return made({ "--no-check" }, {}) end
	--: is_function(command.no_check, {  }, { OfBrzGitlabLogin })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzGitlabLogin })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzGitlabLogin })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzGitlabLogin })
	M.gitlab_login = command
end

--: OfBrzGrep = { is = "brz grep", words = List(String), places = List(Place) }
--: extends(OfBrzGrep, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz grep", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzGrep })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "grep" }, list)
	 end
	--: is_function(command.call, { List(OfBrzGrep) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzGrep })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzGrep })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzGrep })
	function command.color(value) return made({ "--color=" .. words.text(value) }, {  }) end
	--: is_function(command.color, { String }, { OfBrzGrep })
	function command.diff() return made({ "--diff" }, {}) end
	--: is_function(command.diff, {  }, { OfBrzGrep })
	function command.exclude(value) return made({ "--exclude=" .. words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfBrzGrep })
	function command.files_with_matches() return made({ "--files-with-matches" }, {}) end
	--: is_function(command.files_with_matches, {  }, { OfBrzGrep })
	function command.files_without_match() return made({ "--files-without-match" }, {}) end
	--: is_function(command.files_without_match, {  }, { OfBrzGrep })
	function command.fixed_string() return made({ "--fixed-string" }, {}) end
	--: is_function(command.fixed_string, {  }, { OfBrzGrep })
	function command.from_root() return made({ "--from-root" }, {}) end
	--: is_function(command.from_root, {  }, { OfBrzGrep })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzGrep })
	function command.ignore_case() return made({ "--ignore-case" }, {}) end
	--: is_function(command.ignore_case, {  }, { OfBrzGrep })
	function command.include(value) return made({ "--include=" .. words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfBrzGrep })
	function command.levels(value) return made({ "--levels=" .. words.number(value) }, {  }) end
	--: is_function(command.levels, { Number }, { OfBrzGrep })
	function command.line_number() return made({ "--line-number" }, {}) end
	--: is_function(command.line_number, {  }, { OfBrzGrep })
	function command.no_recursive() return made({ "--no-recursive" }, {}) end
	--: is_function(command.no_recursive, {  }, { OfBrzGrep })
	function command.null() return made({ "--null" }, {}) end
	--: is_function(command.null, {  }, { OfBrzGrep })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzGrep })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzGrep })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzGrep })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzGrep })
	M.grep = command
end

--: OfBrzIgnore = { is = "brz ignore", words = List(String), places = List(Place) }
--: extends(OfBrzIgnore, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz ignore", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzIgnore })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "ignore" }, list)
	 end
	--: is_function(command.call, { List(OfBrzIgnore) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzIgnore })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzIgnore })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzIgnore })
	function command.default_rules() return made({ "--default-rules" }, {}) end
	--: is_function(command.default_rules, {  }, { OfBrzIgnore })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzIgnore })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzIgnore })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzIgnore })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzIgnore })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzIgnore })
	M.ignore = command
end

--: OfBrzIgnored = { is = "brz ignored", words = List(String), places = List(Place) }
--: extends(OfBrzIgnored, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz ignored", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzIgnored })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "ignored" }, list)
	 end
	--: is_function(command.call, { List(OfBrzIgnored) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzIgnored })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzIgnored })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzIgnored })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzIgnored })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzIgnored })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzIgnored })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzIgnored })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzIgnored })
	M.ignored = command
end

--: OfBrzImport = { is = "brz import", words = List(String), places = List(Place) }
--: extends(OfBrzImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz import", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzImport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "import" }, list)
	 end
	--: is_function(command.call, { List(OfBrzImport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzImport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzImport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzImport })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzImport })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzImport })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzImport })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzImport })
	M.import = command
end

--: OfBrzInfo = { is = "brz info", words = List(String), places = List(Place) }
--: extends(OfBrzInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz info", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzInfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "info" }, list)
	 end
	--: is_function(command.call, { List(OfBrzInfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzInfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzInfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzInfo })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzInfo })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzInfo })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzInfo })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzInfo })
	M.info = command
end

--: OfBrzInit = { is = "brz init", words = List(String), places = List(Place) }
--: extends(OfBrzInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz init", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzInit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "init" }, list)
	 end
	--: is_function(command.call, { List(OfBrzInit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzInit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzInit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzInit })
	function command.append_revisions_only() return made({ "--append-revisions-only" }, {}) end
	--: is_function(command.append_revisions_only, {  }, { OfBrzInit })
	function command.create_prefix() return made({ "--create-prefix" }, {}) end
	--: is_function(command.create_prefix, {  }, { OfBrzInit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzInit })
	function command.no_tree() return made({ "--no-tree" }, {}) end
	--: is_function(command.no_tree, {  }, { OfBrzInit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzInit })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzInit })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzInit })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfBrzInit })
	function command._2a() return made({ "--2a" }, {}) end
	--: is_function(command._2a, {  }, { OfBrzInit })
	function command.bzr() return made({ "--bzr" }, {}) end
	--: is_function(command.bzr, {  }, { OfBrzInit })
	function command.default() return made({ "--default" }, {}) end
	--: is_function(command.default, {  }, { OfBrzInit })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfBrzInit })
	function command.git_bare() return made({ "--git-bare" }, {}) end
	--: is_function(command.git_bare, {  }, { OfBrzInit })
	M.init = command
end

--: OfBrzInitSharedRepository = { is = "brz init-shared-repository", words = List(String), places = List(Place) }
--: extends(OfBrzInitSharedRepository, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz init-shared-repository", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzInitSharedRepository })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "init-shared-repository" }, list)
	 end
	--: is_function(command.call, { List(OfBrzInitSharedRepository) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzInitSharedRepository })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzInitSharedRepository })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzInitSharedRepository })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzInitSharedRepository })
	function command.no_trees() return made({ "--no-trees" }, {}) end
	--: is_function(command.no_trees, {  }, { OfBrzInitSharedRepository })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzInitSharedRepository })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzInitSharedRepository })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzInitSharedRepository })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfBrzInitSharedRepository })
	function command._2a() return made({ "--2a" }, {}) end
	--: is_function(command._2a, {  }, { OfBrzInitSharedRepository })
	function command.bzr() return made({ "--bzr" }, {}) end
	--: is_function(command.bzr, {  }, { OfBrzInitSharedRepository })
	function command.default() return made({ "--default" }, {}) end
	--: is_function(command.default, {  }, { OfBrzInitSharedRepository })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfBrzInitSharedRepository })
	function command.git_bare() return made({ "--git-bare" }, {}) end
	--: is_function(command.git_bare, {  }, { OfBrzInitSharedRepository })
	M.init_shared_repository = command
end

--: OfBrzJoin = { is = "brz join", words = List(String), places = List(Place) }
--: extends(OfBrzJoin, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz join", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzJoin })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "join" }, list)
	 end
	--: is_function(command.call, { List(OfBrzJoin) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzJoin })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzJoin })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzJoin })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzJoin })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzJoin })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzJoin })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzJoin })
	M.join = command
end

--: OfBrzLandMergeProposal = { is = "brz land-merge-proposal", words = List(String), places = List(Place) }
--: extends(OfBrzLandMergeProposal, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz land-merge-proposal", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzLandMergeProposal })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "land-merge-proposal" }, list)
	 end
	--: is_function(command.call, { List(OfBrzLandMergeProposal) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzLandMergeProposal })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzLandMergeProposal })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzLandMergeProposal })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzLandMergeProposal })
	function command.message(value) return made({ "--message=" .. words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfBrzLandMergeProposal })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzLandMergeProposal })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzLandMergeProposal })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzLandMergeProposal })
	M.land_merge_proposal = command
end

--: OfBrzLaunchpadLogin = { is = "brz launchpad-login", words = List(String), places = List(Place) }
--: extends(OfBrzLaunchpadLogin, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz launchpad-login", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzLaunchpadLogin })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "launchpad-login" }, list)
	 end
	--: is_function(command.call, { List(OfBrzLaunchpadLogin) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzLaunchpadLogin })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzLaunchpadLogin })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzLaunchpadLogin })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzLaunchpadLogin })
	function command.no_check() return made({ "--no-check" }, {}) end
	--: is_function(command.no_check, {  }, { OfBrzLaunchpadLogin })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzLaunchpadLogin })
	function command.service_root(value) return made({ "--service-root=" .. words.text(value) }, {  }) end
	--: is_function(command.service_root, { String }, { OfBrzLaunchpadLogin })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzLaunchpadLogin })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzLaunchpadLogin })
	M.launchpad_login = command
end

--: OfBrzLaunchpadLogout = { is = "brz launchpad-logout", words = List(String), places = List(Place) }
--: extends(OfBrzLaunchpadLogout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz launchpad-logout", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzLaunchpadLogout })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "launchpad-logout" }, list)
	 end
	--: is_function(command.call, { List(OfBrzLaunchpadLogout) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzLaunchpadLogout })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzLaunchpadLogout })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzLaunchpadLogout })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzLaunchpadLogout })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzLaunchpadLogout })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzLaunchpadLogout })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzLaunchpadLogout })
	M.launchpad_logout = command
end

--: OfBrzLaunchpadOpen = { is = "brz launchpad-open", words = List(String), places = List(Place) }
--: extends(OfBrzLaunchpadOpen, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz launchpad-open", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzLaunchpadOpen })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "launchpad-open" }, list)
	 end
	--: is_function(command.call, { List(OfBrzLaunchpadOpen) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzLaunchpadOpen })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzLaunchpadOpen })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzLaunchpadOpen })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfBrzLaunchpadOpen })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzLaunchpadOpen })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzLaunchpadOpen })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzLaunchpadOpen })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzLaunchpadOpen })
	M.launchpad_open = command
end

--: OfBrzLinkTree = { is = "brz link-tree", words = List(String), places = List(Place) }
--: extends(OfBrzLinkTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz link-tree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzLinkTree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "link-tree" }, list)
	 end
	--: is_function(command.call, { List(OfBrzLinkTree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzLinkTree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzLinkTree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzLinkTree })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzLinkTree })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzLinkTree })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzLinkTree })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzLinkTree })
	M.link_tree = command
end

--: OfBrzLog = { is = "brz log", words = List(String), places = List(Place) }
--: extends(OfBrzLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz log", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzLog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "log" }, list)
	 end
	--: is_function(command.call, { List(OfBrzLog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzLog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzLog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzLog })
	function command.authors(value) return made({ "--authors=" .. words.text(value) }, {  }) end
	--: is_function(command.authors, { String }, { OfBrzLog })
	function command.change(value) return made({ "--change=" .. words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfBrzLog })
	function command.exclude_common_ancestry() return made({ "--exclude-common-ancestry" }, {}) end
	--: is_function(command.exclude_common_ancestry, {  }, { OfBrzLog })
	function command.forward() return made({ "--forward" }, {}) end
	--: is_function(command.forward, {  }, { OfBrzLog })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzLog })
	function command.include_merged() return made({ "--include-merged" }, {}) end
	--: is_function(command.include_merged, {  }, { OfBrzLog })
	function command.levels(value) return made({ "--levels=" .. words.number(value) }, {  }) end
	--: is_function(command.levels, { Number }, { OfBrzLog })
	function command.limit(value) return made({ "--limit=" .. words.number(value) }, {  }) end
	--: is_function(command.limit, { Number }, { OfBrzLog })
	function command.match(value) return made({ "--match=" .. words.text(value) }, {  }) end
	--: is_function(command.match, { String }, { OfBrzLog })
	function command.match_author(value) return made({ "--match-author=" .. words.text(value) }, {  }) end
	--: is_function(command.match_author, { String }, { OfBrzLog })
	function command.match_bugs(value) return made({ "--match-bugs=" .. words.text(value) }, {  }) end
	--: is_function(command.match_bugs, { String }, { OfBrzLog })
	function command.match_committer(value) return made({ "--match-committer=" .. words.text(value) }, {  }) end
	--: is_function(command.match_committer, { String }, { OfBrzLog })
	function command.match_message(value) return made({ "--match-message=" .. words.text(value) }, {  }) end
	--: is_function(command.match_message, { String }, { OfBrzLog })
	function command.omit_merges() return made({ "--omit-merges" }, {}) end
	--: is_function(command.omit_merges, {  }, { OfBrzLog })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzLog })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzLog })
	function command.show_diff() return made({ "--show-diff" }, {}) end
	--: is_function(command.show_diff, {  }, { OfBrzLog })
	function command.show_ids() return made({ "--show-ids" }, {}) end
	--: is_function(command.show_ids, {  }, { OfBrzLog })
	function command.signatures() return made({ "--signatures" }, {}) end
	--: is_function(command.signatures, {  }, { OfBrzLog })
	function command.timezone(value) return made({ "--timezone=" .. words.text(value) }, {  }) end
	--: is_function(command.timezone, { String }, { OfBrzLog })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzLog })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzLog })
	function command.log_format(value) return made({ "--log-format=" .. words.text(value) }, {  }) end
	--: is_function(command.log_format, { String }, { OfBrzLog })
	function command.gnu_changelog() return made({ "--gnu-changelog" }, {}) end
	--: is_function(command.gnu_changelog, {  }, { OfBrzLog })
	function command.line() return made({ "--line" }, {}) end
	--: is_function(command.line, {  }, { OfBrzLog })
	function command.long() return made({ "--long" }, {}) end
	--: is_function(command.long, {  }, { OfBrzLog })
	function command.short() return made({ "--short" }, {}) end
	--: is_function(command.short, {  }, { OfBrzLog })
	function command.rX() return made({ "-rX" }, {}) end
	--: is_function(command.rX, {  }, { OfBrzLog })
	function command.rX_() return made({ "-rX." }, {}) end
	--: is_function(command.rX_, {  }, { OfBrzLog })
	function command.r_1() return made({ "-r-1" }, {}) end
	--: is_function(command.r_1, {  }, { OfBrzLog })
	function command.r_10_() return made({ "-r-10." }, {}) end
	--: is_function(command.r_10_, {  }, { OfBrzLog })
	function command.rsubmit__() return made({ "-rsubmit:." }, {}) end
	--: is_function(command.rsubmit__, {  }, { OfBrzLog })
	function command.rancestor_path_() return made({ "-rancestor:path." }, {}) end
	--: is_function(command.rancestor_path_, {  }, { OfBrzLog })
	function command.rdate_yesterday_() return made({ "-rdate:yesterday." }, {}) end
	--: is_function(command.rdate_yesterday_, {  }, { OfBrzLog })
	M.log = command
end

--: OfBrzLpFindProposal = { is = "brz lp-find-proposal", words = List(String), places = List(Place) }
--: extends(OfBrzLpFindProposal, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz lp-find-proposal", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzLpFindProposal })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "lp-find-proposal" }, list)
	 end
	--: is_function(command.call, { List(OfBrzLpFindProposal) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzLpFindProposal })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzLpFindProposal })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzLpFindProposal })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzLpFindProposal })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzLpFindProposal })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzLpFindProposal })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzLpFindProposal })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzLpFindProposal })
	M.lp_find_proposal = command
end

--: OfBrzLs = { is = "brz ls", words = List(String), places = List(Place) }
--: extends(OfBrzLs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz ls", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzLs })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "ls" }, list)
	 end
	--: is_function(command.call, { List(OfBrzLs) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzLs })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzLs })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzLs })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzLs })
	function command.from_root() return made({ "--from-root" }, {}) end
	--: is_function(command.from_root, {  }, { OfBrzLs })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzLs })
	function command.ignored() return made({ "--ignored" }, {}) end
	--: is_function(command.ignored, {  }, { OfBrzLs })
	function command.kind(value) return made({ "--kind=" .. words.text(value) }, {  }) end
	--: is_function(command.kind, { String }, { OfBrzLs })
	function command.null() return made({ "--null" }, {}) end
	--: is_function(command.null, {  }, { OfBrzLs })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzLs })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfBrzLs })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzLs })
	function command.show_ids() return made({ "--show-ids" }, {}) end
	--: is_function(command.show_ids, {  }, { OfBrzLs })
	function command.unknown() return made({ "--unknown" }, {}) end
	--: is_function(command.unknown, {  }, { OfBrzLs })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzLs })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzLs })
	function command.versioned() return made({ "--versioned" }, {}) end
	--: is_function(command.versioned, {  }, { OfBrzLs })
	M.ls = command
end

--: OfBrzMerge = { is = "brz merge", words = List(String), places = List(Place) }
--: extends(OfBrzMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz merge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzMerge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "merge" }, list)
	 end
	--: is_function(command.call, { List(OfBrzMerge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzMerge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzMerge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzMerge })
	function command.change(value) return made({ "--change=" .. words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfBrzMerge })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzMerge })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfBrzMerge })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzMerge })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfBrzMerge })
	function command.preview() return made({ "--preview" }, {}) end
	--: is_function(command.preview, {  }, { OfBrzMerge })
	function command.pull() return made({ "--pull" }, {}) end
	--: is_function(command.pull, {  }, { OfBrzMerge })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzMerge })
	function command.remember() return made({ "--remember" }, {}) end
	--: is_function(command.remember, {  }, { OfBrzMerge })
	function command.reprocess() return made({ "--reprocess" }, {}) end
	--: is_function(command.reprocess, {  }, { OfBrzMerge })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzMerge })
	function command.show_base() return made({ "--show-base" }, {}) end
	--: is_function(command.show_base, {  }, { OfBrzMerge })
	function command.uncommitted() return made({ "--uncommitted" }, {}) end
	--: is_function(command.uncommitted, {  }, { OfBrzMerge })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzMerge })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzMerge })
	function command.merge_type(value) return made({ "--merge-type=" .. words.text(value) }, {  }) end
	--: is_function(command.merge_type, { String }, { OfBrzMerge })
	function command.diff3() return made({ "--diff3" }, {}) end
	--: is_function(command.diff3, {  }, { OfBrzMerge })
	function command.lca() return made({ "--lca" }, {}) end
	--: is_function(command.lca, {  }, { OfBrzMerge })
	function command.merge3() return made({ "--merge3" }, {}) end
	--: is_function(command.merge3, {  }, { OfBrzMerge })
	function command.weave() return made({ "--weave" }, {}) end
	--: is_function(command.weave, {  }, { OfBrzMerge })
	M.merge = command
end

--: OfBrzMissing = { is = "brz missing", words = List(String), places = List(Place) }
--: extends(OfBrzMissing, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz missing", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzMissing })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "missing" }, list)
	 end
	--: is_function(command.call, { List(OfBrzMissing) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzMissing })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzMissing })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzMissing })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzMissing })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzMissing })
	function command.include_merged() return made({ "--include-merged" }, {}) end
	--: is_function(command.include_merged, {  }, { OfBrzMissing })
	function command.mine_only() return made({ "--mine-only" }, {}) end
	--: is_function(command.mine_only, {  }, { OfBrzMissing })
	function command.my_revision(value) return made({ "--my-revision=" .. words.text(value) }, {  }) end
	--: is_function(command.my_revision, { String }, { OfBrzMissing })
	function command.other() return made({ "--other" }, {}) end
	--: is_function(command.other, {  }, { OfBrzMissing })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzMissing })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfBrzMissing })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzMissing })
	function command.show_ids() return made({ "--show-ids" }, {}) end
	--: is_function(command.show_ids, {  }, { OfBrzMissing })
	function command.theirs_only() return made({ "--theirs-only" }, {}) end
	--: is_function(command.theirs_only, {  }, { OfBrzMissing })
	function command.this() return made({ "--this" }, {}) end
	--: is_function(command.this, {  }, { OfBrzMissing })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzMissing })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzMissing })
	function command.log_format(value) return made({ "--log-format=" .. words.text(value) }, {  }) end
	--: is_function(command.log_format, { String }, { OfBrzMissing })
	function command.gnu_changelog() return made({ "--gnu-changelog" }, {}) end
	--: is_function(command.gnu_changelog, {  }, { OfBrzMissing })
	function command.line() return made({ "--line" }, {}) end
	--: is_function(command.line, {  }, { OfBrzMissing })
	function command.long() return made({ "--long" }, {}) end
	--: is_function(command.long, {  }, { OfBrzMissing })
	function command.short() return made({ "--short" }, {}) end
	--: is_function(command.short, {  }, { OfBrzMissing })
	M.missing = command
end

--: OfBrzMkdir = { is = "brz mkdir", words = List(String), places = List(Place) }
--: extends(OfBrzMkdir, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz mkdir", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzMkdir })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "mkdir" }, list)
	 end
	--: is_function(command.call, { List(OfBrzMkdir) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzMkdir })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzMkdir })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzMkdir })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzMkdir })
	function command.parents() return made({ "--parents" }, {}) end
	--: is_function(command.parents, {  }, { OfBrzMkdir })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzMkdir })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzMkdir })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzMkdir })
	M.mkdir = command
end

--: OfBrzMv = { is = "brz mv", words = List(String), places = List(Place) }
--: extends(OfBrzMv, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz mv", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzMv })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "mv" }, list)
	 end
	--: is_function(command.call, { List(OfBrzMv) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzMv })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzMv })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzMv })
	function command.after() return made({ "--after" }, {}) end
	--: is_function(command.after, {  }, { OfBrzMv })
	function command.auto() return made({ "--auto" }, {}) end
	--: is_function(command.auto, {  }, { OfBrzMv })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfBrzMv })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzMv })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzMv })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzMv })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzMv })
	M.mv = command
end

--: OfBrzNick = { is = "brz nick", words = List(String), places = List(Place) }
--: extends(OfBrzNick, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz nick", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzNick })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "nick" }, list)
	 end
	--: is_function(command.call, { List(OfBrzNick) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzNick })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzNick })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzNick })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzNick })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzNick })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzNick })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzNick })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzNick })
	M.nick = command
end

--: OfBrzPack = { is = "brz pack", words = List(String), places = List(Place) }
--: extends(OfBrzPack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz pack", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzPack })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "pack" }, list)
	 end
	--: is_function(command.call, { List(OfBrzPack) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzPack })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzPack })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzPack })
	function command.clean_obsolete_packs() return made({ "--clean-obsolete-packs" }, {}) end
	--: is_function(command.clean_obsolete_packs, {  }, { OfBrzPack })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzPack })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzPack })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzPack })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzPack })
	M.pack = command
end

--: OfBrzPatch = { is = "brz patch", words = List(String), places = List(Place) }
--: extends(OfBrzPatch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz patch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzPatch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "patch" }, list)
	 end
	--: is_function(command.call, { List(OfBrzPatch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzPatch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzPatch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzPatch })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzPatch })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzPatch })
	function command.silent() return made({ "--silent" }, {}) end
	--: is_function(command.silent, {  }, { OfBrzPatch })
	function command.strip(value) return made({ "--strip=" .. words.text(value) }, {  }) end
	--: is_function(command.strip, { String }, { OfBrzPatch })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzPatch })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzPatch })
	M.patch = command
end

--: OfBrzPing = { is = "brz ping", words = List(String), places = List(Place) }
--: extends(OfBrzPing, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz ping", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzPing })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "ping" }, list)
	 end
	--: is_function(command.call, { List(OfBrzPing) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzPing })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzPing })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzPing })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzPing })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzPing })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzPing })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzPing })
	M.ping = command
end

--: OfBrzPlugins = { is = "brz plugins", words = List(String), places = List(Place) }
--: extends(OfBrzPlugins, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz plugins", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzPlugins })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "plugins" }, list)
	 end
	--: is_function(command.call, { List(OfBrzPlugins) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzPlugins })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzPlugins })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzPlugins })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzPlugins })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzPlugins })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzPlugins })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzPlugins })
	M.plugins = command
end

--: OfBrzProposeMerge = { is = "brz propose-merge", words = List(String), places = List(Place) }
--: extends(OfBrzProposeMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz propose-merge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzProposeMerge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "propose-merge" }, list)
	 end
	--: is_function(command.call, { List(OfBrzProposeMerge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzProposeMerge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzProposeMerge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzProposeMerge })
	function command.allow_collaboration() return made({ "--allow-collaboration" }, {}) end
	--: is_function(command.allow_collaboration, {  }, { OfBrzProposeMerge })
	function command.allow_empty() return made({ "--allow-empty" }, {}) end
	--: is_function(command.allow_empty, {  }, { OfBrzProposeMerge })
	function command.auto() return made({ "--auto" }, {}) end
	--: is_function(command.auto, {  }, { OfBrzProposeMerge })
	function command.commit_message(value) return made({ "--commit-message=" .. words.text(value) }, {  }) end
	--: is_function(command.commit_message, { String }, { OfBrzProposeMerge })
	function command.delete_source_after_merge() return made({ "--delete-source-after-merge" }, {}) end
	--: is_function(command.delete_source_after_merge, {  }, { OfBrzProposeMerge })
	function command.description(value) return made({ "--description=" .. words.text(value) }, {  }) end
	--: is_function(command.description, { String }, { OfBrzProposeMerge })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzProposeMerge })
	function command.forge(value) return made({ "--forge=" .. words.text(value) }, {  }) end
	--: is_function(command.forge, { String }, { OfBrzProposeMerge })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzProposeMerge })
	function command.labels(value) return made({ "--labels=" .. words.text(value) }, {  }) end
	--: is_function(command.labels, { String }, { OfBrzProposeMerge })
	function command.name(value) return made({ "--name=" .. words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfBrzProposeMerge })
	function command.no_allow_lossy() return made({ "--no-allow-lossy" }, {}) end
	--: is_function(command.no_allow_lossy, {  }, { OfBrzProposeMerge })
	function command.open() return made({ "--open" }, {}) end
	--: is_function(command.open, {  }, { OfBrzProposeMerge })
	function command.overwrite() return made({ "--overwrite" }, {}) end
	--: is_function(command.overwrite, {  }, { OfBrzProposeMerge })
	function command.prerequisite(value) return made({ "--prerequisite=" .. words.text(value) }, {  }) end
	--: is_function(command.prerequisite, { String }, { OfBrzProposeMerge })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzProposeMerge })
	function command.reviewers(value) return made({ "--reviewers=" .. words.text(value) }, {  }) end
	--: is_function(command.reviewers, { String }, { OfBrzProposeMerge })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzProposeMerge })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzProposeMerge })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzProposeMerge })
	function command.wip() return made({ "--wip" }, {}) end
	--: is_function(command.wip, {  }, { OfBrzProposeMerge })
	M.propose_merge = command
end

--: OfBrzPublishDerived = { is = "brz publish-derived", words = List(String), places = List(Place) }
--: extends(OfBrzPublishDerived, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz publish-derived", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzPublishDerived })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "publish-derived" }, list)
	 end
	--: is_function(command.call, { List(OfBrzPublishDerived) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzPublishDerived })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzPublishDerived })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzPublishDerived })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzPublishDerived })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzPublishDerived })
	function command.name(value) return made({ "--name=" .. words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfBrzPublishDerived })
	function command.no_allow_lossy() return made({ "--no-allow-lossy" }, {}) end
	--: is_function(command.no_allow_lossy, {  }, { OfBrzPublishDerived })
	function command.overwrite() return made({ "--overwrite" }, {}) end
	--: is_function(command.overwrite, {  }, { OfBrzPublishDerived })
	function command.owner(value) return made({ "--owner=" .. words.text(value) }, {  }) end
	--: is_function(command.owner, { String }, { OfBrzPublishDerived })
	function command.project(value) return made({ "--project=" .. words.text(value) }, {  }) end
	--: is_function(command.project, { String }, { OfBrzPublishDerived })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzPublishDerived })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzPublishDerived })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzPublishDerived })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzPublishDerived })
	M.publish_derived = command
end

--: OfBrzPull = { is = "brz pull", words = List(String), places = List(Place) }
--: extends(OfBrzPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz pull", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzPull })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "pull" }, list)
	 end
	--: is_function(command.call, { List(OfBrzPull) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzPull })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzPull })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzPull })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzPull })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzPull })
	function command.local_() return made({ "--local" }, {}) end
	--: is_function(command.local_, {  }, { OfBrzPull })
	function command.overwrite() return made({ "--overwrite" }, {}) end
	--: is_function(command.overwrite, {  }, { OfBrzPull })
	function command.overwrite_tags() return made({ "--overwrite-tags" }, {}) end
	--: is_function(command.overwrite_tags, {  }, { OfBrzPull })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzPull })
	function command.remember() return made({ "--remember" }, {}) end
	--: is_function(command.remember, {  }, { OfBrzPull })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzPull })
	function command.show_base() return made({ "--show-base" }, {}) end
	--: is_function(command.show_base, {  }, { OfBrzPull })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzPull })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzPull })
	function command.Olog_format(value) return made({ "-Olog_format=" .. words.text(value) }, {  }) end
	--: is_function(command.Olog_format, { String }, { OfBrzPull })
	M.pull = command
end

--: OfBrzPush = { is = "brz push", words = List(String), places = List(Place) }
--: extends(OfBrzPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz push", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzPush })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "push" }, list)
	 end
	--: is_function(command.call, { List(OfBrzPush) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzPush })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzPush })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzPush })
	function command.create_prefix() return made({ "--create-prefix" }, {}) end
	--: is_function(command.create_prefix, {  }, { OfBrzPush })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzPush })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzPush })
	function command.lossy() return made({ "--lossy" }, {}) end
	--: is_function(command.lossy, {  }, { OfBrzPush })
	function command.no_tree() return made({ "--no-tree" }, {}) end
	--: is_function(command.no_tree, {  }, { OfBrzPush })
	function command.overwrite() return made({ "--overwrite" }, {}) end
	--: is_function(command.overwrite, {  }, { OfBrzPush })
	function command.overwrite_tags() return made({ "--overwrite-tags" }, {}) end
	--: is_function(command.overwrite_tags, {  }, { OfBrzPush })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzPush })
	function command.remember() return made({ "--remember" }, {}) end
	--: is_function(command.remember, {  }, { OfBrzPush })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzPush })
	function command.stacked() return made({ "--stacked" }, {}) end
	--: is_function(command.stacked, {  }, { OfBrzPush })
	function command.stacked_on(value) return made({ "--stacked-on=" .. words.text(value) }, {  }) end
	--: is_function(command.stacked_on, { String }, { OfBrzPush })
	function command.strict() return made({ "--strict" }, {}) end
	--: is_function(command.strict, {  }, { OfBrzPush })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzPush })
	function command.use_existing_dir() return made({ "--use-existing-dir" }, {}) end
	--: is_function(command.use_existing_dir, {  }, { OfBrzPush })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzPush })
	function command.no_remember() return made({ "--no-remember" }, {}) end
	--: is_function(command.no_remember, {  }, { OfBrzPush })
	function command.Olog_format(value) return made({ "-Olog_format=" .. words.text(value) }, {  }) end
	--: is_function(command.Olog_format, { String }, { OfBrzPush })
	M.push = command
end

--: OfBrzRebase = { is = "brz rebase", words = List(String), places = List(Place) }
--: extends(OfBrzRebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz rebase", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzRebase })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "rebase" }, list)
	 end
	--: is_function(command.call, { List(OfBrzRebase) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzRebase })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzRebase })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzRebase })
	function command.always_rebase_merges() return made({ "--always-rebase-merges" }, {}) end
	--: is_function(command.always_rebase_merges, {  }, { OfBrzRebase })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzRebase })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfBrzRebase })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzRebase })
	function command.onto(value) return made({ "--onto=" .. words.text(value) }, {  }) end
	--: is_function(command.onto, { String }, { OfBrzRebase })
	function command.pending_merges() return made({ "--pending-merges" }, {}) end
	--: is_function(command.pending_merges, {  }, { OfBrzRebase })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzRebase })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzRebase })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzRebase })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzRebase })
	function command.merge_type(value) return made({ "--merge-type=" .. words.text(value) }, {  }) end
	--: is_function(command.merge_type, { String }, { OfBrzRebase })
	function command.diff3() return made({ "--diff3" }, {}) end
	--: is_function(command.diff3, {  }, { OfBrzRebase })
	function command.lca() return made({ "--lca" }, {}) end
	--: is_function(command.lca, {  }, { OfBrzRebase })
	function command.merge3() return made({ "--merge3" }, {}) end
	--: is_function(command.merge3, {  }, { OfBrzRebase })
	function command.weave() return made({ "--weave" }, {}) end
	--: is_function(command.weave, {  }, { OfBrzRebase })
	M.rebase = command
end

--: OfBrzRebaseAbort = { is = "brz rebase-abort", words = List(String), places = List(Place) }
--: extends(OfBrzRebaseAbort, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz rebase-abort", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzRebaseAbort })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "rebase-abort" }, list)
	 end
	--: is_function(command.call, { List(OfBrzRebaseAbort) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzRebaseAbort })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzRebaseAbort })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzRebaseAbort })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzRebaseAbort })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzRebaseAbort })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzRebaseAbort })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzRebaseAbort })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzRebaseAbort })
	M.rebase_abort = command
end

--: OfBrzRebaseContinue = { is = "brz rebase-continue", words = List(String), places = List(Place) }
--: extends(OfBrzRebaseContinue, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz rebase-continue", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzRebaseContinue })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "rebase-continue" }, list)
	 end
	--: is_function(command.call, { List(OfBrzRebaseContinue) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzRebaseContinue })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzRebaseContinue })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzRebaseContinue })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzRebaseContinue })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzRebaseContinue })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzRebaseContinue })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzRebaseContinue })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzRebaseContinue })
	function command.merge_type(value) return made({ "--merge-type=" .. words.text(value) }, {  }) end
	--: is_function(command.merge_type, { String }, { OfBrzRebaseContinue })
	function command.diff3() return made({ "--diff3" }, {}) end
	--: is_function(command.diff3, {  }, { OfBrzRebaseContinue })
	function command.lca() return made({ "--lca" }, {}) end
	--: is_function(command.lca, {  }, { OfBrzRebaseContinue })
	function command.merge3() return made({ "--merge3" }, {}) end
	--: is_function(command.merge3, {  }, { OfBrzRebaseContinue })
	function command.weave() return made({ "--weave" }, {}) end
	--: is_function(command.weave, {  }, { OfBrzRebaseContinue })
	M.rebase_continue = command
end

--: OfBrzRebaseForeign = { is = "brz rebase-foreign", words = List(String), places = List(Place) }
--: extends(OfBrzRebaseForeign, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz rebase-foreign", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzRebaseForeign })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "rebase-foreign" }, list)
	 end
	--: is_function(command.call, { List(OfBrzRebaseForeign) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzRebaseForeign })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzRebaseForeign })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzRebaseForeign })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzRebaseForeign })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzRebaseForeign })
	function command.idmap_file(value) return made({ "--idmap-file=" .. words.text(value) }, {  }) end
	--: is_function(command.idmap_file, { String }, { OfBrzRebaseForeign })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzRebaseForeign })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzRebaseForeign })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzRebaseForeign })
	M.rebase_foreign = command
end

--: OfBrzRebaseTodo = { is = "brz rebase-todo", words = List(String), places = List(Place) }
--: extends(OfBrzRebaseTodo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz rebase-todo", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzRebaseTodo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "rebase-todo" }, list)
	 end
	--: is_function(command.call, { List(OfBrzRebaseTodo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzRebaseTodo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzRebaseTodo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzRebaseTodo })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzRebaseTodo })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzRebaseTodo })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzRebaseTodo })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzRebaseTodo })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzRebaseTodo })
	M.rebase_todo = command
end

--: OfBrzReconcile = { is = "brz reconcile", words = List(String), places = List(Place) }
--: extends(OfBrzReconcile, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz reconcile", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzReconcile })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "reconcile" }, list)
	 end
	--: is_function(command.call, { List(OfBrzReconcile) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzReconcile })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzReconcile })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzReconcile })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzReconcile })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzReconcile })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzReconcile })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzReconcile })
	M.reconcile = command
end

--: OfBrzReconfigure = { is = "brz reconfigure", words = List(String), places = List(Place) }
--: extends(OfBrzReconfigure, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz reconfigure", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzReconfigure })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "reconfigure" }, list)
	 end
	--: is_function(command.call, { List(OfBrzReconfigure) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzReconfigure })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzReconfigure })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzReconfigure })
	function command.bind_to(value) return made({ "--bind-to=" .. words.text(value) }, {  }) end
	--: is_function(command.bind_to, { String }, { OfBrzReconfigure })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfBrzReconfigure })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzReconfigure })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzReconfigure })
	function command.stacked_on(value) return made({ "--stacked-on=" .. words.text(value) }, {  }) end
	--: is_function(command.stacked_on, { String }, { OfBrzReconfigure })
	function command.unstacked() return made({ "--unstacked" }, {}) end
	--: is_function(command.unstacked, {  }, { OfBrzReconfigure })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzReconfigure })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzReconfigure })
	function command.with_no_trees() return made({ "--with-no-trees" }, {}) end
	--: is_function(command.with_no_trees, {  }, { OfBrzReconfigure })
	function command.with_trees() return made({ "--with-trees" }, {}) end
	--: is_function(command.with_trees, {  }, { OfBrzReconfigure })
	function command.standalone() return made({ "--standalone" }, {}) end
	--: is_function(command.standalone, {  }, { OfBrzReconfigure })
	function command.use_shared() return made({ "--use-shared" }, {}) end
	--: is_function(command.use_shared, {  }, { OfBrzReconfigure })
	function command.branch() return made({ "--branch" }, {}) end
	--: is_function(command.branch, {  }, { OfBrzReconfigure })
	function command.checkout() return made({ "--checkout" }, {}) end
	--: is_function(command.checkout, {  }, { OfBrzReconfigure })
	function command.lightweight_checkout() return made({ "--lightweight-checkout" }, {}) end
	--: is_function(command.lightweight_checkout, {  }, { OfBrzReconfigure })
	function command.tree() return made({ "--tree" }, {}) end
	--: is_function(command.tree, {  }, { OfBrzReconfigure })
	M.reconfigure = command
end

--: OfBrzRemerge = { is = "brz remerge", words = List(String), places = List(Place) }
--: extends(OfBrzRemerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz remerge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzRemerge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "remerge" }, list)
	 end
	--: is_function(command.call, { List(OfBrzRemerge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzRemerge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzRemerge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzRemerge })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzRemerge })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzRemerge })
	function command.reprocess() return made({ "--reprocess" }, {}) end
	--: is_function(command.reprocess, {  }, { OfBrzRemerge })
	function command.show_base() return made({ "--show-base" }, {}) end
	--: is_function(command.show_base, {  }, { OfBrzRemerge })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzRemerge })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzRemerge })
	function command.merge_type(value) return made({ "--merge-type=" .. words.text(value) }, {  }) end
	--: is_function(command.merge_type, { String }, { OfBrzRemerge })
	function command.diff3() return made({ "--diff3" }, {}) end
	--: is_function(command.diff3, {  }, { OfBrzRemerge })
	function command.lca() return made({ "--lca" }, {}) end
	--: is_function(command.lca, {  }, { OfBrzRemerge })
	function command.merge3() return made({ "--merge3" }, {}) end
	--: is_function(command.merge3, {  }, { OfBrzRemerge })
	function command.weave() return made({ "--weave" }, {}) end
	--: is_function(command.weave, {  }, { OfBrzRemerge })
	M.remerge = command
end

--: OfBrzRemove = { is = "brz remove", words = List(String), places = List(Place) }
--: extends(OfBrzRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz remove", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzRemove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "remove" }, list)
	 end
	--: is_function(command.call, { List(OfBrzRemove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzRemove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzRemove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzRemove })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzRemove })
	function command.new() return made({ "--new" }, {}) end
	--: is_function(command.new, {  }, { OfBrzRemove })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzRemove })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzRemove })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzRemove })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfBrzRemove })
	function command.no_backup() return made({ "--no-backup" }, {}) end
	--: is_function(command.no_backup, {  }, { OfBrzRemove })
	function command.safe() return made({ "--safe" }, {}) end
	--: is_function(command.safe, {  }, { OfBrzRemove })
	M.remove = command
end

--: OfBrzRemoveBranch = { is = "brz remove-branch", words = List(String), places = List(Place) }
--: extends(OfBrzRemoveBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz remove-branch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzRemoveBranch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "remove-branch" }, list)
	 end
	--: is_function(command.call, { List(OfBrzRemoveBranch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzRemoveBranch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzRemoveBranch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzRemoveBranch })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzRemoveBranch })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfBrzRemoveBranch })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzRemoveBranch })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzRemoveBranch })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzRemoveBranch })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzRemoveBranch })
	M.remove_branch = command
end

--: OfBrzRemoveTree = { is = "brz remove-tree", words = List(String), places = List(Place) }
--: extends(OfBrzRemoveTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz remove-tree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzRemoveTree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "remove-tree" }, list)
	 end
	--: is_function(command.call, { List(OfBrzRemoveTree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzRemoveTree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzRemoveTree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzRemoveTree })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfBrzRemoveTree })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzRemoveTree })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzRemoveTree })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzRemoveTree })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzRemoveTree })
	M.remove_tree = command
end

--: OfBrzRenames = { is = "brz renames", words = List(String), places = List(Place) }
--: extends(OfBrzRenames, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz renames", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzRenames })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "renames" }, list)
	 end
	--: is_function(command.call, { List(OfBrzRenames) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzRenames })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzRenames })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzRenames })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzRenames })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzRenames })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzRenames })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzRenames })
	M.renames = command
end

--: OfBrzResolve = { is = "brz resolve", words = List(String), places = List(Place) }
--: extends(OfBrzResolve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz resolve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzResolve })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "resolve" }, list)
	 end
	--: is_function(command.call, { List(OfBrzResolve) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzResolve })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzResolve })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzResolve })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfBrzResolve })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzResolve })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzResolve })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzResolve })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzResolve })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzResolve })
	function command.action(value) return made({ "--action=" .. words.text(value) }, {  }) end
	--: is_function(command.action, { String }, { OfBrzResolve })
	function command.auto() return made({ "--auto" }, {}) end
	--: is_function(command.auto, {  }, { OfBrzResolve })
	function command.done() return made({ "--done" }, {}) end
	--: is_function(command.done, {  }, { OfBrzResolve })
	function command.take_other() return made({ "--take-other" }, {}) end
	--: is_function(command.take_other, {  }, { OfBrzResolve })
	function command.take_this() return made({ "--take-this" }, {}) end
	--: is_function(command.take_this, {  }, { OfBrzResolve })
	M.resolve = command
end

--: OfBrzRevert = { is = "brz revert", words = List(String), places = List(Place) }
--: extends(OfBrzRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz revert", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzRevert })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "revert" }, list)
	 end
	--: is_function(command.call, { List(OfBrzRevert) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzRevert })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzRevert })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzRevert })
	function command.forget_merges() return made({ "--forget-merges" }, {}) end
	--: is_function(command.forget_merges, {  }, { OfBrzRevert })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzRevert })
	function command.no_backup() return made({ "--no-backup" }, {}) end
	--: is_function(command.no_backup, {  }, { OfBrzRevert })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzRevert })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzRevert })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzRevert })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzRevert })
	M.revert = command
end

--: OfBrzRevno = { is = "brz revno", words = List(String), places = List(Place) }
--: extends(OfBrzRevno, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz revno", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzRevno })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "revno" }, list)
	 end
	--: is_function(command.call, { List(OfBrzRevno) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzRevno })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzRevno })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzRevno })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzRevno })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzRevno })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzRevno })
	function command.tree() return made({ "--tree" }, {}) end
	--: is_function(command.tree, {  }, { OfBrzRevno })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzRevno })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzRevno })
	M.revno = command
end

--: OfBrzRoot = { is = "brz root", words = List(String), places = List(Place) }
--: extends(OfBrzRoot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz root", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzRoot })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "root" }, list)
	 end
	--: is_function(command.call, { List(OfBrzRoot) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzRoot })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzRoot })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzRoot })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzRoot })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzRoot })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzRoot })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzRoot })
	M.root = command
end

--: OfBrzSend = { is = "brz send", words = List(String), places = List(Place) }
--: extends(OfBrzSend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz send", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzSend })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "send" }, list)
	 end
	--: is_function(command.call, { List(OfBrzSend) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzSend })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzSend })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzSend })
	function command.body(value) return made({ "--body=" .. words.text(value) }, {  }) end
	--: is_function(command.body, { String }, { OfBrzSend })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfBrzSend })
	function command.from(value) return made({ "--from=" .. words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfBrzSend })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzSend })
	function command.mail_to(value) return made({ "--mail-to=" .. words.text(value) }, {  }) end
	--: is_function(command.mail_to, { String }, { OfBrzSend })
	function command.message(value) return made({ "--message=" .. words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfBrzSend })
	function command.no_bundle() return made({ "--no-bundle" }, {}) end
	--: is_function(command.no_bundle, {  }, { OfBrzSend })
	function command.no_patch() return made({ "--no-patch" }, {}) end
	--: is_function(command.no_patch, {  }, { OfBrzSend })
	function command.output(value) return made({ "--output=" .. words.text(value) }, {  }) end
	--: is_function(command.output, { String }, { OfBrzSend })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzSend })
	function command.remember() return made({ "--remember" }, {}) end
	--: is_function(command.remember, {  }, { OfBrzSend })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzSend })
	function command.strict() return made({ "--strict" }, {}) end
	--: is_function(command.strict, {  }, { OfBrzSend })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzSend })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzSend })
	M.send = command
end

--: OfBrzServe = { is = "brz serve", words = List(String), places = List(Place) }
--: extends(OfBrzServe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz serve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzServe })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "serve" }, list)
	 end
	--: is_function(command.call, { List(OfBrzServe) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzServe })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzServe })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzServe })
	function command.allow_writes() return made({ "--allow-writes" }, {}) end
	--: is_function(command.allow_writes, {  }, { OfBrzServe })
	function command.client_timeout(value) return made({ "--client-timeout=" .. words.text(value) }, {  }) end
	--: is_function(command.client_timeout, { String }, { OfBrzServe })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzServe })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzServe })
	function command.inet() return made({ "--inet" }, {}) end
	--: is_function(command.inet, {  }, { OfBrzServe })
	function command.listen(value) return made({ "--listen=" .. words.text(value) }, {  }) end
	--: is_function(command.listen, { String }, { OfBrzServe })
	function command.port(value) return made({ "--port=" .. words.text(value) }, {  }) end
	--: is_function(command.port, { String }, { OfBrzServe })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzServe })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzServe })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzServe })
	function command.protocol(value) return made({ "--protocol=" .. words.text(value) }, {  }) end
	--: is_function(command.protocol, { String }, { OfBrzServe })
	function command.bzr() return made({ "--bzr" }, {}) end
	--: is_function(command.bzr, {  }, { OfBrzServe })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfBrzServe })
	function command.git_receive_pack() return made({ "--git-receive-pack" }, {}) end
	--: is_function(command.git_receive_pack, {  }, { OfBrzServe })
	function command.git_upload_pack() return made({ "--git-upload-pack" }, {}) end
	--: is_function(command.git_upload_pack, {  }, { OfBrzServe })
	M.serve = command
end

--: OfBrzShelve = { is = "brz shelve", words = List(String), places = List(Place) }
--: extends(OfBrzShelve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz shelve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzShelve })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "shelve" }, list)
	 end
	--: is_function(command.call, { List(OfBrzShelve) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzShelve })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzShelve })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzShelve })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfBrzShelve })
	function command.destroy() return made({ "--destroy" }, {}) end
	--: is_function(command.destroy, {  }, { OfBrzShelve })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzShelve })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzShelve })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfBrzShelve })
	function command.message(value) return made({ "--message=" .. words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfBrzShelve })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzShelve })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzShelve })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzShelve })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzShelve })
	function command.plain() return made({ "--plain" }, {}) end
	--: is_function(command.plain, {  }, { OfBrzShelve })
	M.shelve = command
end

--: OfBrzSignMyCommits = { is = "brz sign-my-commits", words = List(String), places = List(Place) }
--: extends(OfBrzSignMyCommits, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz sign-my-commits", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzSignMyCommits })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "sign-my-commits" }, list)
	 end
	--: is_function(command.call, { List(OfBrzSignMyCommits) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzSignMyCommits })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzSignMyCommits })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzSignMyCommits })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfBrzSignMyCommits })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzSignMyCommits })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzSignMyCommits })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzSignMyCommits })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzSignMyCommits })
	M.sign_my_commits = command
end

--: OfBrzSplit = { is = "brz split", words = List(String), places = List(Place) }
--: extends(OfBrzSplit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz split", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzSplit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "split" }, list)
	 end
	--: is_function(command.call, { List(OfBrzSplit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzSplit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzSplit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzSplit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzSplit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzSplit })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzSplit })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzSplit })
	M.split = command
end

--: OfBrzStatus = { is = "brz status", words = List(String), places = List(Place) }
--: extends(OfBrzStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz status", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzStatus })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "status" }, list)
	 end
	--: is_function(command.call, { List(OfBrzStatus) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzStatus })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzStatus })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzStatus })
	function command.change(value) return made({ "--change=" .. words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfBrzStatus })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzStatus })
	function command.no_classify() return made({ "--no-classify" }, {}) end
	--: is_function(command.no_classify, {  }, { OfBrzStatus })
	function command.no_pending() return made({ "--no-pending" }, {}) end
	--: is_function(command.no_pending, {  }, { OfBrzStatus })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzStatus })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzStatus })
	function command.short() return made({ "--short" }, {}) end
	--: is_function(command.short, {  }, { OfBrzStatus })
	function command.show_ids() return made({ "--show-ids" }, {}) end
	--: is_function(command.show_ids, {  }, { OfBrzStatus })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzStatus })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzStatus })
	function command.versioned() return made({ "--versioned" }, {}) end
	--: is_function(command.versioned, {  }, { OfBrzStatus })
	M.status = command
end

--: OfBrzSwitch = { is = "brz switch", words = List(String), places = List(Place) }
--: extends(OfBrzSwitch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz switch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzSwitch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "switch" }, list)
	 end
	--: is_function(command.call, { List(OfBrzSwitch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzSwitch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzSwitch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzSwitch })
	function command.create_branch() return made({ "--create-branch" }, {}) end
	--: is_function(command.create_branch, {  }, { OfBrzSwitch })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzSwitch })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfBrzSwitch })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzSwitch })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzSwitch })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzSwitch })
	function command.store() return made({ "--store" }, {}) end
	--: is_function(command.store, {  }, { OfBrzSwitch })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzSwitch })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzSwitch })
	M.switch = command
end

--: OfBrzTag = { is = "brz tag", words = List(String), places = List(Place) }
--: extends(OfBrzTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz tag", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzTag })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "tag" }, list)
	 end
	--: is_function(command.call, { List(OfBrzTag) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzTag })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzTag })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzTag })
	function command.delete() return made({ "--delete" }, {}) end
	--: is_function(command.delete, {  }, { OfBrzTag })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzTag })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfBrzTag })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzTag })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzTag })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzTag })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzTag })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzTag })
	M.tag = command
end

--: OfBrzTags = { is = "brz tags", words = List(String), places = List(Place) }
--: extends(OfBrzTags, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz tags", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzTags })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "tags" }, list)
	 end
	--: is_function(command.call, { List(OfBrzTags) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzTags })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzTags })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzTags })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzTags })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzTags })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzTags })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzTags })
	function command.show_ids() return made({ "--show-ids" }, {}) end
	--: is_function(command.show_ids, {  }, { OfBrzTags })
	function command.sort(value) return made({ "--sort=" .. words.text(value) }, {  }) end
	--: is_function(command.sort, { String }, { OfBrzTags })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzTags })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzTags })
	M.tags = command
end

--: OfBrzTestament = { is = "brz testament", words = List(String), places = List(Place) }
--: extends(OfBrzTestament, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz testament", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzTestament })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "testament" }, list)
	 end
	--: is_function(command.call, { List(OfBrzTestament) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzTestament })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzTestament })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzTestament })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzTestament })
	function command.long() return made({ "--long" }, {}) end
	--: is_function(command.long, {  }, { OfBrzTestament })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzTestament })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzTestament })
	function command.strict() return made({ "--strict" }, {}) end
	--: is_function(command.strict, {  }, { OfBrzTestament })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzTestament })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzTestament })
	M.testament = command
end

--: OfBrzUnbind = { is = "brz unbind", words = List(String), places = List(Place) }
--: extends(OfBrzUnbind, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz unbind", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzUnbind })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "unbind" }, list)
	 end
	--: is_function(command.call, { List(OfBrzUnbind) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzUnbind })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzUnbind })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzUnbind })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzUnbind })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzUnbind })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzUnbind })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzUnbind })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzUnbind })
	M.unbind = command
end

--: OfBrzUncommit = { is = "brz uncommit", words = List(String), places = List(Place) }
--: extends(OfBrzUncommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz uncommit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzUncommit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "uncommit" }, list)
	 end
	--: is_function(command.call, { List(OfBrzUncommit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzUncommit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzUncommit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzUncommit })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfBrzUncommit })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfBrzUncommit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzUncommit })
	function command.keep_tags() return made({ "--keep-tags" }, {}) end
	--: is_function(command.keep_tags, {  }, { OfBrzUncommit })
	function command.local_() return made({ "--local" }, {}) end
	--: is_function(command.local_, {  }, { OfBrzUncommit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzUncommit })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzUncommit })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzUncommit })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzUncommit })
	M.uncommit = command
end

--: OfBrzUnshelve = { is = "brz unshelve", words = List(String), places = List(Place) }
--: extends(OfBrzUnshelve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz unshelve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzUnshelve })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "unshelve" }, list)
	 end
	--: is_function(command.call, { List(OfBrzUnshelve) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzUnshelve })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzUnshelve })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzUnshelve })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzUnshelve })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzUnshelve })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzUnshelve })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzUnshelve })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzUnshelve })
	function command.apply() return made({ "--apply" }, {}) end
	--: is_function(command.apply, {  }, { OfBrzUnshelve })
	function command.delete_only() return made({ "--delete-only" }, {}) end
	--: is_function(command.delete_only, {  }, { OfBrzUnshelve })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfBrzUnshelve })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfBrzUnshelve })
	function command.preview() return made({ "--preview" }, {}) end
	--: is_function(command.preview, {  }, { OfBrzUnshelve })
	M.unshelve = command
end

--: OfBrzUpdate = { is = "brz update", words = List(String), places = List(Place) }
--: extends(OfBrzUpdate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz update", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzUpdate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "update" }, list)
	 end
	--: is_function(command.call, { List(OfBrzUpdate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzUpdate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzUpdate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzUpdate })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzUpdate })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzUpdate })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzUpdate })
	function command.show_base() return made({ "--show-base" }, {}) end
	--: is_function(command.show_base, {  }, { OfBrzUpdate })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzUpdate })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzUpdate })
	M.update = command
end

--: OfBrzUpgrade = { is = "brz upgrade", words = List(String), places = List(Place) }
--: extends(OfBrzUpgrade, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz upgrade", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzUpgrade })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "upgrade" }, list)
	 end
	--: is_function(command.call, { List(OfBrzUpgrade) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzUpgrade })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzUpgrade })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzUpgrade })
	function command.clean() return made({ "--clean" }, {}) end
	--: is_function(command.clean, {  }, { OfBrzUpgrade })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfBrzUpgrade })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzUpgrade })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzUpgrade })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzUpgrade })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzUpgrade })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfBrzUpgrade })
	function command._2a() return made({ "--2a" }, {}) end
	--: is_function(command._2a, {  }, { OfBrzUpgrade })
	function command.bzr() return made({ "--bzr" }, {}) end
	--: is_function(command.bzr, {  }, { OfBrzUpgrade })
	function command.default() return made({ "--default" }, {}) end
	--: is_function(command.default, {  }, { OfBrzUpgrade })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfBrzUpgrade })
	function command.git_bare() return made({ "--git-bare" }, {}) end
	--: is_function(command.git_bare, {  }, { OfBrzUpgrade })
	M.upgrade = command
end

--: OfBrzUpload = { is = "brz upload", words = List(String), places = List(Place) }
--: extends(OfBrzUpload, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz upload", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzUpload })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "upload" }, list)
	 end
	--: is_function(command.call, { List(OfBrzUpload) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzUpload })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzUpload })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzUpload })
	function command.auto() return made({ "--auto" }, {}) end
	--: is_function(command.auto, {  }, { OfBrzUpload })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzUpload })
	function command.full() return made({ "--full" }, {}) end
	--: is_function(command.full, {  }, { OfBrzUpload })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzUpload })
	function command.overwrite() return made({ "--overwrite" }, {}) end
	--: is_function(command.overwrite, {  }, { OfBrzUpload })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzUpload })
	function command.remember() return made({ "--remember" }, {}) end
	--: is_function(command.remember, {  }, { OfBrzUpload })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzUpload })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzUpload })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzUpload })
	M.upload = command
end

--: OfBrzVerifySignatures = { is = "brz verify-signatures", words = List(String), places = List(Place) }
--: extends(OfBrzVerifySignatures, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz verify-signatures", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzVerifySignatures })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "verify-signatures" }, list)
	 end
	--: is_function(command.call, { List(OfBrzVerifySignatures) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzVerifySignatures })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzVerifySignatures })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzVerifySignatures })
	function command.acceptable_keys(value) return made({ "--acceptable-keys=" .. words.text(value) }, {  }) end
	--: is_function(command.acceptable_keys, { String }, { OfBrzVerifySignatures })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzVerifySignatures })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzVerifySignatures })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzVerifySignatures })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzVerifySignatures })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzVerifySignatures })
	M.verify_signatures = command
end

--: OfBrzVersion = { is = "brz version", words = List(String), places = List(Place) }
--: extends(OfBrzVersion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz version", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzVersion })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "version" }, list)
	 end
	--: is_function(command.call, { List(OfBrzVersion) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzVersion })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzVersion })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzVersion })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzVersion })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzVersion })
	function command.short() return made({ "--short" }, {}) end
	--: is_function(command.short, {  }, { OfBrzVersion })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzVersion })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzVersion })
	M.version = command
end

--: OfBrzVersionInfo = { is = "brz version-info", words = List(String), places = List(Place) }
--: extends(OfBrzVersionInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz version-info", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzVersionInfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "version-info" }, list)
	 end
	--: is_function(command.call, { List(OfBrzVersionInfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzVersionInfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzVersionInfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzVersionInfo })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfBrzVersionInfo })
	function command.check_clean() return made({ "--check-clean" }, {}) end
	--: is_function(command.check_clean, {  }, { OfBrzVersionInfo })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzVersionInfo })
	function command.include_file_revisions() return made({ "--include-file-revisions" }, {}) end
	--: is_function(command.include_file_revisions, {  }, { OfBrzVersionInfo })
	function command.include_history() return made({ "--include-history" }, {}) end
	--: is_function(command.include_history, {  }, { OfBrzVersionInfo })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzVersionInfo })
	function command.revision(value) return made({ "--revision=" .. words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfBrzVersionInfo })
	function command.template(value) return made({ "--template=" .. words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfBrzVersionInfo })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzVersionInfo })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzVersionInfo })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfBrzVersionInfo })
	function command.custom() return made({ "--custom" }, {}) end
	--: is_function(command.custom, {  }, { OfBrzVersionInfo })
	function command.python() return made({ "--python" }, {}) end
	--: is_function(command.python, {  }, { OfBrzVersionInfo })
	function command.rio() return made({ "--rio" }, {}) end
	--: is_function(command.rio, {  }, { OfBrzVersionInfo })
	function command.yaml() return made({ "--yaml" }, {}) end
	--: is_function(command.yaml, {  }, { OfBrzVersionInfo })
	M.version_info = command
end

--: OfBrzVersionInfoVersionInfo = { is = "brz version-info version-info", words = List(String), places = List(Place) }
--: extends(OfBrzVersionInfoVersionInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz version-info version-info", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzVersionInfoVersionInfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "version-info", "version-info" }, list)
	 end
	--: is_function(command.call, { List(OfBrzVersionInfoVersionInfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzVersionInfoVersionInfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzVersionInfoVersionInfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzVersionInfoVersionInfo })
	function command.custom() return made({ "--custom" }, {}) end
	--: is_function(command.custom, {  }, { OfBrzVersionInfoVersionInfo })
	function command.template(value) return made({ "--template=" .. words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfBrzVersionInfoVersionInfo })
	M.version_info_version_info = command
end

--: OfBrzView = { is = "brz view", words = List(String), places = List(Place) }
--: extends(OfBrzView, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz view", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzView })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "view" }, list)
	 end
	--: is_function(command.call, { List(OfBrzView) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzView })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzView })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzView })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfBrzView })
	function command.delete() return made({ "--delete" }, {}) end
	--: is_function(command.delete, {  }, { OfBrzView })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzView })
	function command.name(value) return made({ "--name=" .. words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfBrzView })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzView })
	function command.switch(value) return made({ "--switch=" .. words.text(value) }, {  }) end
	--: is_function(command.switch, { String }, { OfBrzView })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzView })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzView })
	M.view = command
end

--: OfBrzWebOpen = { is = "brz web-open", words = List(String), places = List(Place) }
--: extends(OfBrzWebOpen, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz web-open", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzWebOpen })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "web-open" }, list)
	 end
	--: is_function(command.call, { List(OfBrzWebOpen) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzWebOpen })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzWebOpen })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzWebOpen })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfBrzWebOpen })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzWebOpen })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzWebOpen })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzWebOpen })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzWebOpen })
	M.web_open = command
end

--: OfBrzWhoami = { is = "brz whoami", words = List(String), places = List(Place) }
--: extends(OfBrzWhoami, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz whoami", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzWhoami })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "whoami" }, list)
	 end
	--: is_function(command.call, { List(OfBrzWhoami) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzWhoami })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzWhoami })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzWhoami })
	function command.branch() return made({ "--branch" }, {}) end
	--: is_function(command.branch, {  }, { OfBrzWhoami })
	function command.directory(value) return made({ "--directory=" .. words.text(value) }, {  }) end
	--: is_function(command.directory, { String }, { OfBrzWhoami })
	function command.email() return made({ "--email" }, {}) end
	--: is_function(command.email, {  }, { OfBrzWhoami })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzWhoami })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzWhoami })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzWhoami })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzWhoami })
	M.whoami = command
end

--: OfBrzZshCompletion = { is = "brz zsh-completion", words = List(String), places = List(Place) }
--: extends(OfBrzZshCompletion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "brz zsh-completion", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBrzZshCompletion })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("brz", { "zsh-completion" }, list)
	 end
	--: is_function(command.call, { List(OfBrzZshCompletion) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBrzZshCompletion })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBrzZshCompletion })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBrzZshCompletion })
	function command.function_name(value) return made({ "--function-name=" .. words.text(value) }, {  }) end
	--: is_function(command.function_name, { String }, { OfBrzZshCompletion })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBrzZshCompletion })
	function command.plugin(value) return made({ "--plugin=" .. words.text(value) }, {  }) end
	--: is_function(command.plugin, { String }, { OfBrzZshCompletion })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfBrzZshCompletion })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfBrzZshCompletion })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfBrzZshCompletion })
	M.zsh_completion = command
end

return M
