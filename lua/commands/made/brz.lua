-- Made by lua/commands/from_manuals/write_lua.lua from 97 sources, brz add.help to brz zsh-completion.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfBrz = { is = "brz", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrz, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrz)
		return { is = "brz", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrz))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrz)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrz)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrz)
		return made({ words.checked_text(value) }, {})
	end
	M.itself = command
end

--: OfBrzAdd = { is = "brz add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzAdd)
		return { is = "brz add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfBrzAdd)
		return made({ "--dry-run" }, {})
	end
	function command.file_ids_from(value)
		--: is(value, String)
		--: returns(OfBrzAdd)
		return made({ "--file-ids-from=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzAdd)
		return made({ "--help" }, {})
	end
	function command.no_recurse()
		--: returns(OfBrzAdd)
		return made({ "--no-recurse" }, {})
	end
	function command.quiet()
		--: returns(OfBrzAdd)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzAdd)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzAdd)
		return made({ "--verbose" }, {})
	end
	M.add = command
end

--: OfBrzAlias = { is = "brz alias", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzAlias, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzAlias)
		return { is = "brz alias", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzAlias))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "alias" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzAlias)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzAlias)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzAlias)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzAlias)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzAlias)
		return made({ "--quiet" }, {})
	end
	function command.remove()
		--: returns(OfBrzAlias)
		return made({ "--remove" }, {})
	end
	function command.usage()
		--: returns(OfBrzAlias)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzAlias)
		return made({ "--verbose" }, {})
	end
	M.alias = command
end

--: OfBrzAnnotate = { is = "brz annotate", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzAnnotate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzAnnotate)
		return { is = "brz annotate", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzAnnotate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "annotate" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzAnnotate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzAnnotate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzAnnotate)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfBrzAnnotate)
		return made({ "--all" }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzAnnotate)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzAnnotate)
		return made({ "--help" }, {})
	end
	function command.long()
		--: returns(OfBrzAnnotate)
		return made({ "--long" }, {})
	end
	function command.quiet()
		--: returns(OfBrzAnnotate)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzAnnotate)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.show_ids()
		--: returns(OfBrzAnnotate)
		return made({ "--show-ids" }, {})
	end
	function command.usage()
		--: returns(OfBrzAnnotate)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzAnnotate)
		return made({ "--verbose" }, {})
	end
	M.annotate = command
end

--: OfBrzBashCompletion = { is = "brz bash-completion", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzBashCompletion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzBashCompletion)
		return { is = "brz bash-completion", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzBashCompletion))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "bash-completion" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzBashCompletion)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzBashCompletion)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzBashCompletion)
		return made({ words.checked_text(value) }, {})
	end
	function command.function_name(value)
		--: is(value, String)
		--: returns(OfBrzBashCompletion)
		return made({ "--function-name=" .. words.checked_text(value) }, {  })
	end
	function command.function_only()
		--: returns(OfBrzBashCompletion)
		return made({ "--function-only" }, {})
	end
	function command.help()
		--: returns(OfBrzBashCompletion)
		return made({ "--help" }, {})
	end
	function command.plugin(value)
		--: is(value, String)
		--: returns(OfBrzBashCompletion)
		return made({ "--plugin=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfBrzBashCompletion)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzBashCompletion)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzBashCompletion)
		return made({ "--verbose" }, {})
	end
	M.bash_completion = command
end

--: OfBrzBind = { is = "brz bind", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzBind, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzBind)
		return { is = "brz bind", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzBind))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "bind" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzBind)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzBind)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzBind)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzBind)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzBind)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzBind)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzBind)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzBind)
		return made({ "--verbose" }, {})
	end
	M.bind = command
end

--: OfBrzBisect = { is = "brz bisect", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzBisect)
		return { is = "brz bisect", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzBisect))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "bisect" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzBisect)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzBisect)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzBisect)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzBisect)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzBisect)
		return made({ "--help" }, {})
	end
	function command.output(value)
		--: is(value, String)
		--: returns(OfBrzBisect)
		return made({ "--output=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfBrzBisect)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzBisect)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzBisect)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzBisect)
		return made({ "--verbose" }, {})
	end
	M.bisect = command
end

--: OfBrzBisectBisect = { is = "brz bisect bisect", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzBisectBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzBisectBisect)
		return { is = "brz bisect bisect", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzBisectBisect))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "bisect", "bisect" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzBisectBisect)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzBisectBisect)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzBisectBisect)
		return made({ words.checked_text(value) }, {})
	end
	function command.r(value)
		--: is(value, String)
		--: returns(OfBrzBisectBisect)
		return made({ "-r", words.checked_text(value) }, {  })
	end
	function command.o(value)
		--: is(value, Place)
		--: returns(OfBrzBisectBisect)
		return made({ "-o", value.path }, { value })
	end
	M.bisect_bisect = command
end

--: OfBrzBranch = { is = "brz branch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzBranch)
		return { is = "brz branch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzBranch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "branch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzBranch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzBranch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzBranch)
		return made({ words.checked_text(value) }, {})
	end
	function command.bind()
		--: returns(OfBrzBranch)
		return made({ "--bind" }, {})
	end
	function command.colocated_branch(value)
		--: is(value, String)
		--: returns(OfBrzBranch)
		return made({ "--colocated-branch=" .. words.checked_text(value) }, {  })
	end
	function command.files_from(value)
		--: is(value, String)
		--: returns(OfBrzBranch)
		return made({ "--files-from=" .. words.checked_text(value) }, {  })
	end
	function command.hardlink()
		--: returns(OfBrzBranch)
		return made({ "--hardlink" }, {})
	end
	function command.help()
		--: returns(OfBrzBranch)
		return made({ "--help" }, {})
	end
	function command.no_recurse_nested()
		--: returns(OfBrzBranch)
		return made({ "--no-recurse-nested" }, {})
	end
	function command.no_tree()
		--: returns(OfBrzBranch)
		return made({ "--no-tree" }, {})
	end
	function command.quiet()
		--: returns(OfBrzBranch)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzBranch)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.stacked()
		--: returns(OfBrzBranch)
		return made({ "--stacked" }, {})
	end
	function command.standalone()
		--: returns(OfBrzBranch)
		return made({ "--standalone" }, {})
	end
	function command.switch()
		--: returns(OfBrzBranch)
		return made({ "--switch" }, {})
	end
	function command.usage()
		--: returns(OfBrzBranch)
		return made({ "--usage" }, {})
	end
	function command.use_existing_dir()
		--: returns(OfBrzBranch)
		return made({ "--use-existing-dir" }, {})
	end
	function command.verbose()
		--: returns(OfBrzBranch)
		return made({ "--verbose" }, {})
	end
	M.branch = command
end

--: OfBrzBreakLock = { is = "brz break-lock", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzBreakLock, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzBreakLock)
		return { is = "brz break-lock", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzBreakLock))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "break-lock" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzBreakLock)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzBreakLock)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzBreakLock)
		return made({ words.checked_text(value) }, {})
	end
	function command.config()
		--: returns(OfBrzBreakLock)
		return made({ "--config" }, {})
	end
	function command.force()
		--: returns(OfBrzBreakLock)
		return made({ "--force" }, {})
	end
	function command.help()
		--: returns(OfBrzBreakLock)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzBreakLock)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzBreakLock)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzBreakLock)
		return made({ "--verbose" }, {})
	end
	M.break_lock = command
end

--: OfBrzCat = { is = "brz cat", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzCat)
		return { is = "brz cat", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzCat))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "cat" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzCat)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzCat)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzCat)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzCat)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.filters()
		--: returns(OfBrzCat)
		return made({ "--filters" }, {})
	end
	function command.help()
		--: returns(OfBrzCat)
		return made({ "--help" }, {})
	end
	function command.name_from_revision()
		--: returns(OfBrzCat)
		return made({ "--name-from-revision" }, {})
	end
	function command.quiet()
		--: returns(OfBrzCat)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzCat)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzCat)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzCat)
		return made({ "--verbose" }, {})
	end
	M.cat = command
end

--: OfBrzCheck = { is = "brz check", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzCheck, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzCheck)
		return { is = "brz check", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzCheck))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "check" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzCheck)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzCheck)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzCheck)
		return made({ words.checked_text(value) }, {})
	end
	function command.branch()
		--: returns(OfBrzCheck)
		return made({ "--branch" }, {})
	end
	function command.help()
		--: returns(OfBrzCheck)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzCheck)
		return made({ "--quiet" }, {})
	end
	function command.repo()
		--: returns(OfBrzCheck)
		return made({ "--repo" }, {})
	end
	function command.tree()
		--: returns(OfBrzCheck)
		return made({ "--tree" }, {})
	end
	function command.usage()
		--: returns(OfBrzCheck)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzCheck)
		return made({ "--verbose" }, {})
	end
	M.check = command
end

--: OfBrzCheckout = { is = "brz checkout", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzCheckout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzCheckout)
		return { is = "brz checkout", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzCheckout))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "checkout" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzCheckout)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzCheckout)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzCheckout)
		return made({ words.checked_text(value) }, {})
	end
	function command.files_from(value)
		--: is(value, String)
		--: returns(OfBrzCheckout)
		return made({ "--files-from=" .. words.checked_text(value) }, {  })
	end
	function command.hardlink()
		--: returns(OfBrzCheckout)
		return made({ "--hardlink" }, {})
	end
	function command.help()
		--: returns(OfBrzCheckout)
		return made({ "--help" }, {})
	end
	function command.lightweight()
		--: returns(OfBrzCheckout)
		return made({ "--lightweight" }, {})
	end
	function command.quiet()
		--: returns(OfBrzCheckout)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzCheckout)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzCheckout)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzCheckout)
		return made({ "--verbose" }, {})
	end
	M.checkout = command
end

--: OfBrzCleanTree = { is = "brz clean-tree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzCleanTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzCleanTree)
		return { is = "brz clean-tree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzCleanTree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "clean-tree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzCleanTree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzCleanTree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzCleanTree)
		return made({ words.checked_text(value) }, {})
	end
	function command.detritus()
		--: returns(OfBrzCleanTree)
		return made({ "--detritus" }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzCleanTree)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfBrzCleanTree)
		return made({ "--dry-run" }, {})
	end
	function command.force()
		--: returns(OfBrzCleanTree)
		return made({ "--force" }, {})
	end
	function command.help()
		--: returns(OfBrzCleanTree)
		return made({ "--help" }, {})
	end
	function command.ignored()
		--: returns(OfBrzCleanTree)
		return made({ "--ignored" }, {})
	end
	function command.quiet()
		--: returns(OfBrzCleanTree)
		return made({ "--quiet" }, {})
	end
	function command.unknown()
		--: returns(OfBrzCleanTree)
		return made({ "--unknown" }, {})
	end
	function command.usage()
		--: returns(OfBrzCleanTree)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzCleanTree)
		return made({ "--verbose" }, {})
	end
	M.clean_tree = command
end

--: OfBrzClone = { is = "brz clone", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzClone)
		return { is = "brz clone", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzClone))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "clone" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzClone)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzClone)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzClone)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzClone)
		return made({ "--help" }, {})
	end
	function command.no_recurse_nested()
		--: returns(OfBrzClone)
		return made({ "--no-recurse-nested" }, {})
	end
	function command.quiet()
		--: returns(OfBrzClone)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzClone)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzClone)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzClone)
		return made({ "--verbose" }, {})
	end
	M.clone = command
end

--: OfBrzCommit = { is = "brz commit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzCommit)
		return { is = "brz commit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzCommit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "commit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzCommit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzCommit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzCommit)
		return made({ words.checked_text(value) }, {})
	end
	function command.author(value)
		--: is(value, String)
		--: returns(OfBrzCommit)
		return made({ "--author=" .. words.checked_text(value) }, {  })
	end
	function command.bugs(value)
		--: is(value, String)
		--: returns(OfBrzCommit)
		return made({ "--bugs=" .. words.checked_text(value) }, {  })
	end
	function command.commit_time(value)
		--: is(value, String)
		--: returns(OfBrzCommit)
		return made({ "--commit-time=" .. words.checked_text(value) }, {  })
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfBrzCommit)
		return made({ "--exclude=" .. words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfBrzCommit)
		return made({ "--file=" .. words.checked_text(value) }, {  })
	end
	function command.fixes(value)
		--: is(value, String)
		--: returns(OfBrzCommit)
		return made({ "--fixes=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzCommit)
		return made({ "--help" }, {})
	end
	function command.local_()
		--: returns(OfBrzCommit)
		return made({ "--local" }, {})
	end
	function command.lossy()
		--: returns(OfBrzCommit)
		return made({ "--lossy" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfBrzCommit)
		return made({ "--message=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfBrzCommit)
		return made({ "--quiet" }, {})
	end
	function command.show_diff()
		--: returns(OfBrzCommit)
		return made({ "--show-diff" }, {})
	end
	function command.strict()
		--: returns(OfBrzCommit)
		return made({ "--strict" }, {})
	end
	function command.unchanged()
		--: returns(OfBrzCommit)
		return made({ "--unchanged" }, {})
	end
	function command.usage()
		--: returns(OfBrzCommit)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzCommit)
		return made({ "--verbose" }, {})
	end
	M.commit = command
end

--: OfBrzCommitterStatistics = { is = "brz committer-statistics", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzCommitterStatistics, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzCommitterStatistics)
		return { is = "brz committer-statistics", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzCommitterStatistics))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "committer-statistics" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzCommitterStatistics)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzCommitterStatistics)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzCommitterStatistics)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzCommitterStatistics)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzCommitterStatistics)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzCommitterStatistics)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.show_class()
		--: returns(OfBrzCommitterStatistics)
		return made({ "--show-class" }, {})
	end
	function command.usage()
		--: returns(OfBrzCommitterStatistics)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzCommitterStatistics)
		return made({ "--verbose" }, {})
	end
	M.committer_statistics = command
end

--: OfBrzConfig = { is = "brz config", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzConfig)
		return { is = "brz config", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzConfig))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "config" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzConfig)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzConfig)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzConfig)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfBrzConfig)
		return made({ "--all" }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzConfig)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzConfig)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzConfig)
		return made({ "--quiet" }, {})
	end
	function command.remove()
		--: returns(OfBrzConfig)
		return made({ "--remove" }, {})
	end
	function command.scope(value)
		--: is(value, String)
		--: returns(OfBrzConfig)
		return made({ "--scope=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzConfig)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzConfig)
		return made({ "--verbose" }, {})
	end
	M.config = command
end

--: OfBrzConflicts = { is = "brz conflicts", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzConflicts, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzConflicts)
		return { is = "brz conflicts", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzConflicts))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "conflicts" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzConflicts)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzConflicts)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzConflicts)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzConflicts)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzConflicts)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzConflicts)
		return made({ "--quiet" }, {})
	end
	function command.text_()
		--: returns(OfBrzConflicts)
		return made({ "--text" }, {})
	end
	function command.usage()
		--: returns(OfBrzConflicts)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzConflicts)
		return made({ "--verbose" }, {})
	end
	M.conflicts = command
end

--: OfBrzCp = { is = "brz cp", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzCp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzCp)
		return { is = "brz cp", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzCp))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "cp" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzCp)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzCp)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzCp)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzCp)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzCp)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzCp)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzCp)
		return made({ "--verbose" }, {})
	end
	M.cp = command
end

--: OfBrzCredits = { is = "brz credits", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzCredits, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzCredits)
		return { is = "brz credits", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzCredits))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "credits" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzCredits)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzCredits)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzCredits)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzCredits)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzCredits)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzCredits)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzCredits)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzCredits)
		return made({ "--verbose" }, {})
	end
	M.credits = command
end

--: OfBrzDeleted = { is = "brz deleted", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzDeleted, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzDeleted)
		return { is = "brz deleted", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzDeleted))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "deleted" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzDeleted)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzDeleted)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzDeleted)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzDeleted)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzDeleted)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzDeleted)
		return made({ "--quiet" }, {})
	end
	function command.show_ids()
		--: returns(OfBrzDeleted)
		return made({ "--show-ids" }, {})
	end
	function command.usage()
		--: returns(OfBrzDeleted)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzDeleted)
		return made({ "--verbose" }, {})
	end
	M.deleted = command
end

--: OfBrzDiff = { is = "brz diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzDiff)
		return { is = "brz diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfBrzDiff)
		return made({ "--change=" .. words.checked_text(value) }, {  })
	end
	function command.check_style()
		--: returns(OfBrzDiff)
		return made({ "--check-style" }, {})
	end
	function command.color(value)
		--: is(value, String)
		--: returns(OfBrzDiff)
		return made({ "--color=" .. words.checked_text(value) }, {  })
	end
	function command.context(value)
		--: is(value, String)
		--: returns(OfBrzDiff)
		return made({ "--context=" .. words.checked_text(value) }, {  })
	end
	function command.diff_options(value)
		--: is(value, String)
		--: returns(OfBrzDiff)
		return made({ "--diff-options=" .. words.checked_text(value) }, {  })
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfBrzDiff)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzDiff)
		return made({ "--help" }, {})
	end
	function command.new(value)
		--: is(value, String)
		--: returns(OfBrzDiff)
		return made({ "--new=" .. words.checked_text(value) }, {  })
	end
	function command.old(value)
		--: is(value, String)
		--: returns(OfBrzDiff)
		return made({ "--old=" .. words.checked_text(value) }, {  })
	end
	function command.prefix(value)
		--: is(value, String)
		--: returns(OfBrzDiff)
		return made({ "--prefix=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfBrzDiff)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzDiff)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzDiff)
		return made({ "--usage" }, {})
	end
	function command.using(value)
		--: is(value, String)
		--: returns(OfBrzDiff)
		return made({ "--using=" .. words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfBrzDiff)
		return made({ "--verbose" }, {})
	end
	M.diff = command
end

--: OfBrzExport = { is = "brz export", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzExport)
		return { is = "brz export", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzExport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "export" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzExport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzExport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzExport)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzExport)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.filters()
		--: returns(OfBrzExport)
		return made({ "--filters" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfBrzExport)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzExport)
		return made({ "--help" }, {})
	end
	function command.per_file_timestamps()
		--: returns(OfBrzExport)
		return made({ "--per-file-timestamps" }, {})
	end
	function command.quiet()
		--: returns(OfBrzExport)
		return made({ "--quiet" }, {})
	end
	function command.recurse_nested()
		--: returns(OfBrzExport)
		return made({ "--recurse-nested" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzExport)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.root(value)
		--: is(value, String)
		--: returns(OfBrzExport)
		return made({ "--root=" .. words.checked_text(value) }, {  })
	end
	function command.uncommitted()
		--: returns(OfBrzExport)
		return made({ "--uncommitted" }, {})
	end
	function command.usage()
		--: returns(OfBrzExport)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzExport)
		return made({ "--verbose" }, {})
	end
	M.export = command
end

--: OfBrzFastImport = { is = "brz fast-import", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzFastImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzFastImport)
		return { is = "brz fast-import", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzFastImport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "fast-import" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzFastImport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzFastImport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzFastImport)
		return made({ words.checked_text(value) }, {})
	end
	function command.autopack(value)
		--: is(value, String)
		--: returns(OfBrzFastImport)
		return made({ "--autopack=" .. words.checked_text(value) }, {  })
	end
	function command.checkpoint(value)
		--: is(value, String)
		--: returns(OfBrzFastImport)
		return made({ "--checkpoint=" .. words.checked_text(value) }, {  })
	end
	function command.count(value)
		--: is(value, String)
		--: returns(OfBrzFastImport)
		return made({ "--count=" .. words.checked_text(value) }, {  })
	end
	function command.export_marks(value)
		--: is(value, String)
		--: returns(OfBrzFastImport)
		return made({ "--export-marks=" .. words.checked_text(value) }, {  })
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfBrzFastImport)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzFastImport)
		return made({ "--help" }, {})
	end
	function command.import_marks(value)
		--: is(value, String)
		--: returns(OfBrzFastImport)
		return made({ "--import-marks=" .. words.checked_text(value) }, {  })
	end
	function command.info(value)
		--: is(value, String)
		--: returns(OfBrzFastImport)
		return made({ "--info=" .. words.checked_text(value) }, {  })
	end
	function command.inv_cache(value)
		--: is(value, String)
		--: returns(OfBrzFastImport)
		return made({ "--inv-cache=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfBrzFastImport)
		return made({ "--quiet" }, {})
	end
	function command.trees()
		--: returns(OfBrzFastImport)
		return made({ "--trees" }, {})
	end
	function command.usage()
		--: returns(OfBrzFastImport)
		return made({ "--usage" }, {})
	end
	function command.user_map(value)
		--: is(value, String)
		--: returns(OfBrzFastImport)
		return made({ "--user-map=" .. words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfBrzFastImport)
		return made({ "--verbose" }, {})
	end
	function command.default()
		--: returns(OfBrzFastImport)
		return made({ "--default" }, {})
	end
	function command.experimental()
		--: returns(OfBrzFastImport)
		return made({ "--experimental" }, {})
	end
	M.fast_import = command
end

--: OfBrzFindMergeProposal = { is = "brz find-merge-proposal", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzFindMergeProposal, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzFindMergeProposal)
		return { is = "brz find-merge-proposal", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzFindMergeProposal))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "find-merge-proposal" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzFindMergeProposal)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzFindMergeProposal)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzFindMergeProposal)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzFindMergeProposal)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzFindMergeProposal)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzFindMergeProposal)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzFindMergeProposal)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzFindMergeProposal)
		return made({ "--verbose" }, {})
	end
	M.find_merge_proposal = command
end

--: OfBrzGitApply = { is = "brz git-apply", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzGitApply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzGitApply)
		return { is = "brz git-apply", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzGitApply))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "git-apply" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzGitApply)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzGitApply)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzGitApply)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfBrzGitApply)
		return made({ "--force" }, {})
	end
	function command.help()
		--: returns(OfBrzGitApply)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzGitApply)
		return made({ "--quiet" }, {})
	end
	function command.signoff()
		--: returns(OfBrzGitApply)
		return made({ "--signoff" }, {})
	end
	function command.usage()
		--: returns(OfBrzGitApply)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzGitApply)
		return made({ "--verbose" }, {})
	end
	M.git_apply = command
end

--: OfBrzGitImport = { is = "brz git-import", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzGitImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzGitImport)
		return { is = "brz git-import", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzGitImport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "git-import" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzGitImport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzGitImport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzGitImport)
		return made({ words.checked_text(value) }, {})
	end
	function command.colocated()
		--: returns(OfBrzGitImport)
		return made({ "--colocated" }, {})
	end
	function command.help()
		--: returns(OfBrzGitImport)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzGitImport)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzGitImport)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzGitImport)
		return made({ "--verbose" }, {})
	end
	function command.dest_format(value)
		--: is(value, String)
		--: returns(OfBrzGitImport)
		return made({ "--dest-format=" .. words.checked_text(value) }, {  })
	end
	function command._2a()
		--: returns(OfBrzGitImport)
		return made({ "--2a" }, {})
	end
	function command.bzr()
		--: returns(OfBrzGitImport)
		return made({ "--bzr" }, {})
	end
	function command.default()
		--: returns(OfBrzGitImport)
		return made({ "--default" }, {})
	end
	function command.git()
		--: returns(OfBrzGitImport)
		return made({ "--git" }, {})
	end
	function command.git_bare()
		--: returns(OfBrzGitImport)
		return made({ "--git-bare" }, {})
	end
	M.git_import = command
end

--: OfBrzGithubLogin = { is = "brz github-login", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzGithubLogin, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzGithubLogin)
		return { is = "brz github-login", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzGithubLogin))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "github-login" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzGithubLogin)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzGithubLogin)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzGithubLogin)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzGithubLogin)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzGithubLogin)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzGithubLogin)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzGithubLogin)
		return made({ "--verbose" }, {})
	end
	M.github_login = command
end

--: OfBrzGitlabLogin = { is = "brz gitlab-login", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzGitlabLogin, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzGitlabLogin)
		return { is = "brz gitlab-login", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzGitlabLogin))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "gitlab-login" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzGitlabLogin)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzGitlabLogin)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzGitlabLogin)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzGitlabLogin)
		return made({ "--help" }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfBrzGitlabLogin)
		return made({ "--name=" .. words.checked_text(value) }, {  })
	end
	function command.no_check()
		--: returns(OfBrzGitlabLogin)
		return made({ "--no-check" }, {})
	end
	function command.quiet()
		--: returns(OfBrzGitlabLogin)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzGitlabLogin)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzGitlabLogin)
		return made({ "--verbose" }, {})
	end
	M.gitlab_login = command
end

--: OfBrzGrep = { is = "brz grep", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzGrep, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzGrep)
		return { is = "brz grep", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzGrep))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "grep" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzGrep)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzGrep)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzGrep)
		return made({ words.checked_text(value) }, {})
	end
	function command.color(value)
		--: is(value, String)
		--: returns(OfBrzGrep)
		return made({ "--color=" .. words.checked_text(value) }, {  })
	end
	function command.diff()
		--: returns(OfBrzGrep)
		return made({ "--diff" }, {})
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfBrzGrep)
		return made({ "--exclude=" .. words.checked_text(value) }, {  })
	end
	function command.files_with_matches()
		--: returns(OfBrzGrep)
		return made({ "--files-with-matches" }, {})
	end
	function command.files_without_match()
		--: returns(OfBrzGrep)
		return made({ "--files-without-match" }, {})
	end
	function command.fixed_string()
		--: returns(OfBrzGrep)
		return made({ "--fixed-string" }, {})
	end
	function command.from_root()
		--: returns(OfBrzGrep)
		return made({ "--from-root" }, {})
	end
	function command.help()
		--: returns(OfBrzGrep)
		return made({ "--help" }, {})
	end
	function command.ignore_case()
		--: returns(OfBrzGrep)
		return made({ "--ignore-case" }, {})
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfBrzGrep)
		return made({ "--include=" .. words.checked_text(value) }, {  })
	end
	function command.levels(value)
		--: is(value, Number)
		--: returns(OfBrzGrep)
		return made({ "--levels=" .. words.text_from_number(value) }, {  })
	end
	function command.line_number()
		--: returns(OfBrzGrep)
		return made({ "--line-number" }, {})
	end
	function command.no_recursive()
		--: returns(OfBrzGrep)
		return made({ "--no-recursive" }, {})
	end
	function command.null()
		--: returns(OfBrzGrep)
		return made({ "--null" }, {})
	end
	function command.quiet()
		--: returns(OfBrzGrep)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzGrep)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzGrep)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzGrep)
		return made({ "--verbose" }, {})
	end
	M.grep = command
end

--: OfBrzIgnore = { is = "brz ignore", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzIgnore, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzIgnore)
		return { is = "brz ignore", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzIgnore))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "ignore" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzIgnore)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzIgnore)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzIgnore)
		return made({ words.checked_text(value) }, {})
	end
	function command.default_rules()
		--: returns(OfBrzIgnore)
		return made({ "--default-rules" }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzIgnore)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzIgnore)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzIgnore)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzIgnore)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzIgnore)
		return made({ "--verbose" }, {})
	end
	M.ignore = command
end

--: OfBrzIgnored = { is = "brz ignored", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzIgnored, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzIgnored)
		return { is = "brz ignored", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzIgnored))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "ignored" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzIgnored)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzIgnored)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzIgnored)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzIgnored)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzIgnored)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzIgnored)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzIgnored)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzIgnored)
		return made({ "--verbose" }, {})
	end
	M.ignored = command
end

--: OfBrzImport = { is = "brz import", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzImport)
		return { is = "brz import", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzImport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "import" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzImport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzImport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzImport)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzImport)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzImport)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzImport)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzImport)
		return made({ "--verbose" }, {})
	end
	M.import = command
end

--: OfBrzInfo = { is = "brz info", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzInfo)
		return { is = "brz info", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzInfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "info" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzInfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzInfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzInfo)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzInfo)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzInfo)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzInfo)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzInfo)
		return made({ "--verbose" }, {})
	end
	M.info = command
end

--: OfBrzInit = { is = "brz init", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzInit)
		return { is = "brz init", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzInit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "init" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzInit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzInit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzInit)
		return made({ words.checked_text(value) }, {})
	end
	function command.append_revisions_only()
		--: returns(OfBrzInit)
		return made({ "--append-revisions-only" }, {})
	end
	function command.create_prefix()
		--: returns(OfBrzInit)
		return made({ "--create-prefix" }, {})
	end
	function command.help()
		--: returns(OfBrzInit)
		return made({ "--help" }, {})
	end
	function command.no_tree()
		--: returns(OfBrzInit)
		return made({ "--no-tree" }, {})
	end
	function command.quiet()
		--: returns(OfBrzInit)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzInit)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzInit)
		return made({ "--verbose" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfBrzInit)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command._2a()
		--: returns(OfBrzInit)
		return made({ "--2a" }, {})
	end
	function command.bzr()
		--: returns(OfBrzInit)
		return made({ "--bzr" }, {})
	end
	function command.default()
		--: returns(OfBrzInit)
		return made({ "--default" }, {})
	end
	function command.git()
		--: returns(OfBrzInit)
		return made({ "--git" }, {})
	end
	function command.git_bare()
		--: returns(OfBrzInit)
		return made({ "--git-bare" }, {})
	end
	M.init = command
end

--: OfBrzInitSharedRepository = { is = "brz init-shared-repository", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzInitSharedRepository, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzInitSharedRepository)
		return { is = "brz init-shared-repository", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzInitSharedRepository))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "init-shared-repository" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzInitSharedRepository)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzInitSharedRepository)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzInitSharedRepository)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzInitSharedRepository)
		return made({ "--help" }, {})
	end
	function command.no_trees()
		--: returns(OfBrzInitSharedRepository)
		return made({ "--no-trees" }, {})
	end
	function command.quiet()
		--: returns(OfBrzInitSharedRepository)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzInitSharedRepository)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzInitSharedRepository)
		return made({ "--verbose" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfBrzInitSharedRepository)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command._2a()
		--: returns(OfBrzInitSharedRepository)
		return made({ "--2a" }, {})
	end
	function command.bzr()
		--: returns(OfBrzInitSharedRepository)
		return made({ "--bzr" }, {})
	end
	function command.default()
		--: returns(OfBrzInitSharedRepository)
		return made({ "--default" }, {})
	end
	function command.git()
		--: returns(OfBrzInitSharedRepository)
		return made({ "--git" }, {})
	end
	function command.git_bare()
		--: returns(OfBrzInitSharedRepository)
		return made({ "--git-bare" }, {})
	end
	M.init_shared_repository = command
end

--: OfBrzJoin = { is = "brz join", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzJoin, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzJoin)
		return { is = "brz join", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzJoin))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "join" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzJoin)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzJoin)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzJoin)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzJoin)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzJoin)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzJoin)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzJoin)
		return made({ "--verbose" }, {})
	end
	M.join = command
end

--: OfBrzLandMergeProposal = { is = "brz land-merge-proposal", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzLandMergeProposal, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzLandMergeProposal)
		return { is = "brz land-merge-proposal", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzLandMergeProposal))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "land-merge-proposal" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzLandMergeProposal)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzLandMergeProposal)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzLandMergeProposal)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzLandMergeProposal)
		return made({ "--help" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfBrzLandMergeProposal)
		return made({ "--message=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfBrzLandMergeProposal)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzLandMergeProposal)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzLandMergeProposal)
		return made({ "--verbose" }, {})
	end
	M.land_merge_proposal = command
end

--: OfBrzLaunchpadLogin = { is = "brz launchpad-login", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzLaunchpadLogin, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzLaunchpadLogin)
		return { is = "brz launchpad-login", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzLaunchpadLogin))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "launchpad-login" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzLaunchpadLogin)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzLaunchpadLogin)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzLaunchpadLogin)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzLaunchpadLogin)
		return made({ "--help" }, {})
	end
	function command.no_check()
		--: returns(OfBrzLaunchpadLogin)
		return made({ "--no-check" }, {})
	end
	function command.quiet()
		--: returns(OfBrzLaunchpadLogin)
		return made({ "--quiet" }, {})
	end
	function command.service_root(value)
		--: is(value, String)
		--: returns(OfBrzLaunchpadLogin)
		return made({ "--service-root=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzLaunchpadLogin)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzLaunchpadLogin)
		return made({ "--verbose" }, {})
	end
	M.launchpad_login = command
end

--: OfBrzLaunchpadLogout = { is = "brz launchpad-logout", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzLaunchpadLogout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzLaunchpadLogout)
		return { is = "brz launchpad-logout", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzLaunchpadLogout))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "launchpad-logout" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzLaunchpadLogout)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzLaunchpadLogout)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzLaunchpadLogout)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzLaunchpadLogout)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzLaunchpadLogout)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzLaunchpadLogout)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzLaunchpadLogout)
		return made({ "--verbose" }, {})
	end
	M.launchpad_logout = command
end

--: OfBrzLaunchpadOpen = { is = "brz launchpad-open", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzLaunchpadOpen, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzLaunchpadOpen)
		return { is = "brz launchpad-open", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzLaunchpadOpen))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "launchpad-open" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzLaunchpadOpen)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzLaunchpadOpen)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzLaunchpadOpen)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfBrzLaunchpadOpen)
		return made({ "--dry-run" }, {})
	end
	function command.help()
		--: returns(OfBrzLaunchpadOpen)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzLaunchpadOpen)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzLaunchpadOpen)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzLaunchpadOpen)
		return made({ "--verbose" }, {})
	end
	M.launchpad_open = command
end

--: OfBrzLinkTree = { is = "brz link-tree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzLinkTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzLinkTree)
		return { is = "brz link-tree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzLinkTree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "link-tree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzLinkTree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzLinkTree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzLinkTree)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzLinkTree)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzLinkTree)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzLinkTree)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzLinkTree)
		return made({ "--verbose" }, {})
	end
	M.link_tree = command
end

--: OfBrzLog = { is = "brz log", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzLog)
		return { is = "brz log", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzLog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "log" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzLog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzLog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzLog)
		return made({ words.checked_text(value) }, {})
	end
	function command.authors(value)
		--: is(value, String)
		--: returns(OfBrzLog)
		return made({ "--authors=" .. words.checked_text(value) }, {  })
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfBrzLog)
		return made({ "--change=" .. words.checked_text(value) }, {  })
	end
	function command.exclude_common_ancestry()
		--: returns(OfBrzLog)
		return made({ "--exclude-common-ancestry" }, {})
	end
	function command.forward()
		--: returns(OfBrzLog)
		return made({ "--forward" }, {})
	end
	function command.help()
		--: returns(OfBrzLog)
		return made({ "--help" }, {})
	end
	function command.include_merged()
		--: returns(OfBrzLog)
		return made({ "--include-merged" }, {})
	end
	function command.levels(value)
		--: is(value, Number)
		--: returns(OfBrzLog)
		return made({ "--levels=" .. words.text_from_number(value) }, {  })
	end
	function command.limit(value)
		--: is(value, Number)
		--: returns(OfBrzLog)
		return made({ "--limit=" .. words.text_from_number(value) }, {  })
	end
	function command.match(value)
		--: is(value, String)
		--: returns(OfBrzLog)
		return made({ "--match=" .. words.checked_text(value) }, {  })
	end
	function command.match_author(value)
		--: is(value, String)
		--: returns(OfBrzLog)
		return made({ "--match-author=" .. words.checked_text(value) }, {  })
	end
	function command.match_bugs(value)
		--: is(value, String)
		--: returns(OfBrzLog)
		return made({ "--match-bugs=" .. words.checked_text(value) }, {  })
	end
	function command.match_committer(value)
		--: is(value, String)
		--: returns(OfBrzLog)
		return made({ "--match-committer=" .. words.checked_text(value) }, {  })
	end
	function command.match_message(value)
		--: is(value, String)
		--: returns(OfBrzLog)
		return made({ "--match-message=" .. words.checked_text(value) }, {  })
	end
	function command.omit_merges()
		--: returns(OfBrzLog)
		return made({ "--omit-merges" }, {})
	end
	function command.quiet()
		--: returns(OfBrzLog)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzLog)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.show_diff()
		--: returns(OfBrzLog)
		return made({ "--show-diff" }, {})
	end
	function command.show_ids()
		--: returns(OfBrzLog)
		return made({ "--show-ids" }, {})
	end
	function command.signatures()
		--: returns(OfBrzLog)
		return made({ "--signatures" }, {})
	end
	function command.timezone(value)
		--: is(value, String)
		--: returns(OfBrzLog)
		return made({ "--timezone=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzLog)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzLog)
		return made({ "--verbose" }, {})
	end
	function command.log_format(value)
		--: is(value, String)
		--: returns(OfBrzLog)
		return made({ "--log-format=" .. words.checked_text(value) }, {  })
	end
	function command.gnu_changelog()
		--: returns(OfBrzLog)
		return made({ "--gnu-changelog" }, {})
	end
	function command.line()
		--: returns(OfBrzLog)
		return made({ "--line" }, {})
	end
	function command.long()
		--: returns(OfBrzLog)
		return made({ "--long" }, {})
	end
	function command.short()
		--: returns(OfBrzLog)
		return made({ "--short" }, {})
	end
	function command.rX()
		--: returns(OfBrzLog)
		return made({ "-rX" }, {})
	end
	function command.rX_()
		--: returns(OfBrzLog)
		return made({ "-rX." }, {})
	end
	function command.r_1()
		--: returns(OfBrzLog)
		return made({ "-r-1" }, {})
	end
	function command.r_10_()
		--: returns(OfBrzLog)
		return made({ "-r-10." }, {})
	end
	function command.rsubmit__()
		--: returns(OfBrzLog)
		return made({ "-rsubmit:." }, {})
	end
	function command.rancestor_path_()
		--: returns(OfBrzLog)
		return made({ "-rancestor:path." }, {})
	end
	function command.rdate_yesterday_()
		--: returns(OfBrzLog)
		return made({ "-rdate:yesterday." }, {})
	end
	M.log = command
end

--: OfBrzLpFindProposal = { is = "brz lp-find-proposal", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzLpFindProposal, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzLpFindProposal)
		return { is = "brz lp-find-proposal", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzLpFindProposal))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "lp-find-proposal" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzLpFindProposal)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzLpFindProposal)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzLpFindProposal)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzLpFindProposal)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzLpFindProposal)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzLpFindProposal)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzLpFindProposal)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzLpFindProposal)
		return made({ "--verbose" }, {})
	end
	M.lp_find_proposal = command
end

--: OfBrzLs = { is = "brz ls", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzLs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzLs)
		return { is = "brz ls", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzLs))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "ls" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzLs)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzLs)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzLs)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzLs)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.from_root()
		--: returns(OfBrzLs)
		return made({ "--from-root" }, {})
	end
	function command.help()
		--: returns(OfBrzLs)
		return made({ "--help" }, {})
	end
	function command.ignored()
		--: returns(OfBrzLs)
		return made({ "--ignored" }, {})
	end
	function command.kind(value)
		--: is(value, String)
		--: returns(OfBrzLs)
		return made({ "--kind=" .. words.checked_text(value) }, {  })
	end
	function command.null()
		--: returns(OfBrzLs)
		return made({ "--null" }, {})
	end
	function command.quiet()
		--: returns(OfBrzLs)
		return made({ "--quiet" }, {})
	end
	function command.recursive()
		--: returns(OfBrzLs)
		return made({ "--recursive" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzLs)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.show_ids()
		--: returns(OfBrzLs)
		return made({ "--show-ids" }, {})
	end
	function command.unknown()
		--: returns(OfBrzLs)
		return made({ "--unknown" }, {})
	end
	function command.usage()
		--: returns(OfBrzLs)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzLs)
		return made({ "--verbose" }, {})
	end
	function command.versioned()
		--: returns(OfBrzLs)
		return made({ "--versioned" }, {})
	end
	M.ls = command
end

--: OfBrzMerge = { is = "brz merge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzMerge)
		return { is = "brz merge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzMerge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "merge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzMerge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzMerge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzMerge)
		return made({ words.checked_text(value) }, {})
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfBrzMerge)
		return made({ "--change=" .. words.checked_text(value) }, {  })
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzMerge)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfBrzMerge)
		return made({ "--force" }, {})
	end
	function command.help()
		--: returns(OfBrzMerge)
		return made({ "--help" }, {})
	end
	function command.interactive()
		--: returns(OfBrzMerge)
		return made({ "--interactive" }, {})
	end
	function command.preview()
		--: returns(OfBrzMerge)
		return made({ "--preview" }, {})
	end
	function command.pull()
		--: returns(OfBrzMerge)
		return made({ "--pull" }, {})
	end
	function command.quiet()
		--: returns(OfBrzMerge)
		return made({ "--quiet" }, {})
	end
	function command.remember()
		--: returns(OfBrzMerge)
		return made({ "--remember" }, {})
	end
	function command.reprocess()
		--: returns(OfBrzMerge)
		return made({ "--reprocess" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzMerge)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.show_base()
		--: returns(OfBrzMerge)
		return made({ "--show-base" }, {})
	end
	function command.uncommitted()
		--: returns(OfBrzMerge)
		return made({ "--uncommitted" }, {})
	end
	function command.usage()
		--: returns(OfBrzMerge)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzMerge)
		return made({ "--verbose" }, {})
	end
	function command.merge_type(value)
		--: is(value, String)
		--: returns(OfBrzMerge)
		return made({ "--merge-type=" .. words.checked_text(value) }, {  })
	end
	function command.diff3()
		--: returns(OfBrzMerge)
		return made({ "--diff3" }, {})
	end
	function command.lca()
		--: returns(OfBrzMerge)
		return made({ "--lca" }, {})
	end
	function command.merge3()
		--: returns(OfBrzMerge)
		return made({ "--merge3" }, {})
	end
	function command.weave()
		--: returns(OfBrzMerge)
		return made({ "--weave" }, {})
	end
	M.merge = command
end

--: OfBrzMissing = { is = "brz missing", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzMissing, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzMissing)
		return { is = "brz missing", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzMissing))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "missing" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzMissing)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzMissing)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzMissing)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzMissing)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzMissing)
		return made({ "--help" }, {})
	end
	function command.include_merged()
		--: returns(OfBrzMissing)
		return made({ "--include-merged" }, {})
	end
	function command.mine_only()
		--: returns(OfBrzMissing)
		return made({ "--mine-only" }, {})
	end
	function command.my_revision(value)
		--: is(value, String)
		--: returns(OfBrzMissing)
		return made({ "--my-revision=" .. words.checked_text(value) }, {  })
	end
	function command.other()
		--: returns(OfBrzMissing)
		return made({ "--other" }, {})
	end
	function command.quiet()
		--: returns(OfBrzMissing)
		return made({ "--quiet" }, {})
	end
	function command.reverse()
		--: returns(OfBrzMissing)
		return made({ "--reverse" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzMissing)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.show_ids()
		--: returns(OfBrzMissing)
		return made({ "--show-ids" }, {})
	end
	function command.theirs_only()
		--: returns(OfBrzMissing)
		return made({ "--theirs-only" }, {})
	end
	function command.this()
		--: returns(OfBrzMissing)
		return made({ "--this" }, {})
	end
	function command.usage()
		--: returns(OfBrzMissing)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzMissing)
		return made({ "--verbose" }, {})
	end
	function command.log_format(value)
		--: is(value, String)
		--: returns(OfBrzMissing)
		return made({ "--log-format=" .. words.checked_text(value) }, {  })
	end
	function command.gnu_changelog()
		--: returns(OfBrzMissing)
		return made({ "--gnu-changelog" }, {})
	end
	function command.line()
		--: returns(OfBrzMissing)
		return made({ "--line" }, {})
	end
	function command.long()
		--: returns(OfBrzMissing)
		return made({ "--long" }, {})
	end
	function command.short()
		--: returns(OfBrzMissing)
		return made({ "--short" }, {})
	end
	M.missing = command
end

--: OfBrzMkdir = { is = "brz mkdir", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzMkdir, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzMkdir)
		return { is = "brz mkdir", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzMkdir))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "mkdir" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzMkdir)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzMkdir)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzMkdir)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzMkdir)
		return made({ "--help" }, {})
	end
	function command.parents()
		--: returns(OfBrzMkdir)
		return made({ "--parents" }, {})
	end
	function command.quiet()
		--: returns(OfBrzMkdir)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzMkdir)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzMkdir)
		return made({ "--verbose" }, {})
	end
	M.mkdir = command
end

--: OfBrzMv = { is = "brz mv", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzMv, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzMv)
		return { is = "brz mv", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzMv))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "mv" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzMv)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzMv)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzMv)
		return made({ words.checked_text(value) }, {})
	end
	function command.after()
		--: returns(OfBrzMv)
		return made({ "--after" }, {})
	end
	function command.auto()
		--: returns(OfBrzMv)
		return made({ "--auto" }, {})
	end
	function command.dry_run()
		--: returns(OfBrzMv)
		return made({ "--dry-run" }, {})
	end
	function command.help()
		--: returns(OfBrzMv)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzMv)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzMv)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzMv)
		return made({ "--verbose" }, {})
	end
	M.mv = command
end

--: OfBrzNick = { is = "brz nick", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzNick, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzNick)
		return { is = "brz nick", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzNick))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "nick" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzNick)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzNick)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzNick)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzNick)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzNick)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzNick)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzNick)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzNick)
		return made({ "--verbose" }, {})
	end
	M.nick = command
end

--: OfBrzPack = { is = "brz pack", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzPack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzPack)
		return { is = "brz pack", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzPack))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "pack" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzPack)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzPack)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzPack)
		return made({ words.checked_text(value) }, {})
	end
	function command.clean_obsolete_packs()
		--: returns(OfBrzPack)
		return made({ "--clean-obsolete-packs" }, {})
	end
	function command.help()
		--: returns(OfBrzPack)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzPack)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzPack)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzPack)
		return made({ "--verbose" }, {})
	end
	M.pack = command
end

--: OfBrzPatch = { is = "brz patch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzPatch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzPatch)
		return { is = "brz patch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzPatch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "patch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzPatch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzPatch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzPatch)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzPatch)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzPatch)
		return made({ "--quiet" }, {})
	end
	function command.silent()
		--: returns(OfBrzPatch)
		return made({ "--silent" }, {})
	end
	function command.strip(value)
		--: is(value, String)
		--: returns(OfBrzPatch)
		return made({ "--strip=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzPatch)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzPatch)
		return made({ "--verbose" }, {})
	end
	M.patch = command
end

--: OfBrzPing = { is = "brz ping", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzPing, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzPing)
		return { is = "brz ping", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzPing))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "ping" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzPing)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzPing)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzPing)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzPing)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzPing)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzPing)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzPing)
		return made({ "--verbose" }, {})
	end
	M.ping = command
end

--: OfBrzPlugins = { is = "brz plugins", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzPlugins, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzPlugins)
		return { is = "brz plugins", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzPlugins))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "plugins" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzPlugins)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzPlugins)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzPlugins)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzPlugins)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzPlugins)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzPlugins)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzPlugins)
		return made({ "--verbose" }, {})
	end
	M.plugins = command
end

--: OfBrzProposeMerge = { is = "brz propose-merge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzProposeMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzProposeMerge)
		return { is = "brz propose-merge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzProposeMerge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "propose-merge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzProposeMerge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzProposeMerge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzProposeMerge)
		return made({ words.checked_text(value) }, {})
	end
	function command.allow_collaboration()
		--: returns(OfBrzProposeMerge)
		return made({ "--allow-collaboration" }, {})
	end
	function command.allow_empty()
		--: returns(OfBrzProposeMerge)
		return made({ "--allow-empty" }, {})
	end
	function command.auto()
		--: returns(OfBrzProposeMerge)
		return made({ "--auto" }, {})
	end
	function command.commit_message(value)
		--: is(value, String)
		--: returns(OfBrzProposeMerge)
		return made({ "--commit-message=" .. words.checked_text(value) }, {  })
	end
	function command.delete_source_after_merge()
		--: returns(OfBrzProposeMerge)
		return made({ "--delete-source-after-merge" }, {})
	end
	function command.description(value)
		--: is(value, String)
		--: returns(OfBrzProposeMerge)
		return made({ "--description=" .. words.checked_text(value) }, {  })
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzProposeMerge)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.forge(value)
		--: is(value, String)
		--: returns(OfBrzProposeMerge)
		return made({ "--forge=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzProposeMerge)
		return made({ "--help" }, {})
	end
	function command.labels(value)
		--: is(value, String)
		--: returns(OfBrzProposeMerge)
		return made({ "--labels=" .. words.checked_text(value) }, {  })
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfBrzProposeMerge)
		return made({ "--name=" .. words.checked_text(value) }, {  })
	end
	function command.no_allow_lossy()
		--: returns(OfBrzProposeMerge)
		return made({ "--no-allow-lossy" }, {})
	end
	function command.open()
		--: returns(OfBrzProposeMerge)
		return made({ "--open" }, {})
	end
	function command.overwrite()
		--: returns(OfBrzProposeMerge)
		return made({ "--overwrite" }, {})
	end
	function command.prerequisite(value)
		--: is(value, String)
		--: returns(OfBrzProposeMerge)
		return made({ "--prerequisite=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfBrzProposeMerge)
		return made({ "--quiet" }, {})
	end
	function command.reviewers(value)
		--: is(value, String)
		--: returns(OfBrzProposeMerge)
		return made({ "--reviewers=" .. words.checked_text(value) }, {  })
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzProposeMerge)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzProposeMerge)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzProposeMerge)
		return made({ "--verbose" }, {})
	end
	function command.wip()
		--: returns(OfBrzProposeMerge)
		return made({ "--wip" }, {})
	end
	M.propose_merge = command
end

--: OfBrzPublishDerived = { is = "brz publish-derived", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzPublishDerived, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzPublishDerived)
		return { is = "brz publish-derived", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzPublishDerived))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "publish-derived" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzPublishDerived)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzPublishDerived)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzPublishDerived)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzPublishDerived)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzPublishDerived)
		return made({ "--help" }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfBrzPublishDerived)
		return made({ "--name=" .. words.checked_text(value) }, {  })
	end
	function command.no_allow_lossy()
		--: returns(OfBrzPublishDerived)
		return made({ "--no-allow-lossy" }, {})
	end
	function command.overwrite()
		--: returns(OfBrzPublishDerived)
		return made({ "--overwrite" }, {})
	end
	function command.owner(value)
		--: is(value, String)
		--: returns(OfBrzPublishDerived)
		return made({ "--owner=" .. words.checked_text(value) }, {  })
	end
	function command.project(value)
		--: is(value, String)
		--: returns(OfBrzPublishDerived)
		return made({ "--project=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfBrzPublishDerived)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzPublishDerived)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzPublishDerived)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzPublishDerived)
		return made({ "--verbose" }, {})
	end
	M.publish_derived = command
end

--: OfBrzPull = { is = "brz pull", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzPull)
		return { is = "brz pull", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzPull))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "pull" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzPull)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzPull)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzPull)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzPull)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzPull)
		return made({ "--help" }, {})
	end
	function command.local_()
		--: returns(OfBrzPull)
		return made({ "--local" }, {})
	end
	function command.overwrite()
		--: returns(OfBrzPull)
		return made({ "--overwrite" }, {})
	end
	function command.overwrite_tags()
		--: returns(OfBrzPull)
		return made({ "--overwrite-tags" }, {})
	end
	function command.quiet()
		--: returns(OfBrzPull)
		return made({ "--quiet" }, {})
	end
	function command.remember()
		--: returns(OfBrzPull)
		return made({ "--remember" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzPull)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.show_base()
		--: returns(OfBrzPull)
		return made({ "--show-base" }, {})
	end
	function command.usage()
		--: returns(OfBrzPull)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzPull)
		return made({ "--verbose" }, {})
	end
	function command.Olog_format(value)
		--: is(value, String)
		--: returns(OfBrzPull)
		return made({ "-Olog_format=" .. words.checked_text(value) }, {  })
	end
	M.pull = command
end

--: OfBrzPush = { is = "brz push", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzPush)
		return { is = "brz push", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzPush))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "push" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzPush)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzPush)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzPush)
		return made({ words.checked_text(value) }, {})
	end
	function command.create_prefix()
		--: returns(OfBrzPush)
		return made({ "--create-prefix" }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzPush)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzPush)
		return made({ "--help" }, {})
	end
	function command.lossy()
		--: returns(OfBrzPush)
		return made({ "--lossy" }, {})
	end
	function command.no_tree()
		--: returns(OfBrzPush)
		return made({ "--no-tree" }, {})
	end
	function command.overwrite()
		--: returns(OfBrzPush)
		return made({ "--overwrite" }, {})
	end
	function command.overwrite_tags()
		--: returns(OfBrzPush)
		return made({ "--overwrite-tags" }, {})
	end
	function command.quiet()
		--: returns(OfBrzPush)
		return made({ "--quiet" }, {})
	end
	function command.remember()
		--: returns(OfBrzPush)
		return made({ "--remember" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzPush)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.stacked()
		--: returns(OfBrzPush)
		return made({ "--stacked" }, {})
	end
	function command.stacked_on(value)
		--: is(value, String)
		--: returns(OfBrzPush)
		return made({ "--stacked-on=" .. words.checked_text(value) }, {  })
	end
	function command.strict()
		--: returns(OfBrzPush)
		return made({ "--strict" }, {})
	end
	function command.usage()
		--: returns(OfBrzPush)
		return made({ "--usage" }, {})
	end
	function command.use_existing_dir()
		--: returns(OfBrzPush)
		return made({ "--use-existing-dir" }, {})
	end
	function command.verbose()
		--: returns(OfBrzPush)
		return made({ "--verbose" }, {})
	end
	function command.no_remember()
		--: returns(OfBrzPush)
		return made({ "--no-remember" }, {})
	end
	function command.Olog_format(value)
		--: is(value, String)
		--: returns(OfBrzPush)
		return made({ "-Olog_format=" .. words.checked_text(value) }, {  })
	end
	M.push = command
end

--: OfBrzRebase = { is = "brz rebase", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzRebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzRebase)
		return { is = "brz rebase", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzRebase))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "rebase" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzRebase)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzRebase)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzRebase)
		return made({ words.checked_text(value) }, {})
	end
	function command.always_rebase_merges()
		--: returns(OfBrzRebase)
		return made({ "--always-rebase-merges" }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzRebase)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfBrzRebase)
		return made({ "--dry-run" }, {})
	end
	function command.help()
		--: returns(OfBrzRebase)
		return made({ "--help" }, {})
	end
	function command.onto(value)
		--: is(value, String)
		--: returns(OfBrzRebase)
		return made({ "--onto=" .. words.checked_text(value) }, {  })
	end
	function command.pending_merges()
		--: returns(OfBrzRebase)
		return made({ "--pending-merges" }, {})
	end
	function command.quiet()
		--: returns(OfBrzRebase)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzRebase)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzRebase)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzRebase)
		return made({ "--verbose" }, {})
	end
	function command.merge_type(value)
		--: is(value, String)
		--: returns(OfBrzRebase)
		return made({ "--merge-type=" .. words.checked_text(value) }, {  })
	end
	function command.diff3()
		--: returns(OfBrzRebase)
		return made({ "--diff3" }, {})
	end
	function command.lca()
		--: returns(OfBrzRebase)
		return made({ "--lca" }, {})
	end
	function command.merge3()
		--: returns(OfBrzRebase)
		return made({ "--merge3" }, {})
	end
	function command.weave()
		--: returns(OfBrzRebase)
		return made({ "--weave" }, {})
	end
	M.rebase = command
end

--: OfBrzRebaseAbort = { is = "brz rebase-abort", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzRebaseAbort, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzRebaseAbort)
		return { is = "brz rebase-abort", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzRebaseAbort))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "rebase-abort" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzRebaseAbort)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzRebaseAbort)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzRebaseAbort)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzRebaseAbort)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzRebaseAbort)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzRebaseAbort)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzRebaseAbort)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzRebaseAbort)
		return made({ "--verbose" }, {})
	end
	M.rebase_abort = command
end

--: OfBrzRebaseContinue = { is = "brz rebase-continue", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzRebaseContinue, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzRebaseContinue)
		return { is = "brz rebase-continue", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzRebaseContinue))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "rebase-continue" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzRebaseContinue)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzRebaseContinue)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzRebaseContinue)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzRebaseContinue)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzRebaseContinue)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzRebaseContinue)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzRebaseContinue)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzRebaseContinue)
		return made({ "--verbose" }, {})
	end
	function command.merge_type(value)
		--: is(value, String)
		--: returns(OfBrzRebaseContinue)
		return made({ "--merge-type=" .. words.checked_text(value) }, {  })
	end
	function command.diff3()
		--: returns(OfBrzRebaseContinue)
		return made({ "--diff3" }, {})
	end
	function command.lca()
		--: returns(OfBrzRebaseContinue)
		return made({ "--lca" }, {})
	end
	function command.merge3()
		--: returns(OfBrzRebaseContinue)
		return made({ "--merge3" }, {})
	end
	function command.weave()
		--: returns(OfBrzRebaseContinue)
		return made({ "--weave" }, {})
	end
	M.rebase_continue = command
end

--: OfBrzRebaseForeign = { is = "brz rebase-foreign", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzRebaseForeign, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzRebaseForeign)
		return { is = "brz rebase-foreign", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzRebaseForeign))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "rebase-foreign" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzRebaseForeign)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzRebaseForeign)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzRebaseForeign)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzRebaseForeign)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzRebaseForeign)
		return made({ "--help" }, {})
	end
	function command.idmap_file(value)
		--: is(value, String)
		--: returns(OfBrzRebaseForeign)
		return made({ "--idmap-file=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfBrzRebaseForeign)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzRebaseForeign)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzRebaseForeign)
		return made({ "--verbose" }, {})
	end
	M.rebase_foreign = command
end

--: OfBrzRebaseTodo = { is = "brz rebase-todo", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzRebaseTodo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzRebaseTodo)
		return { is = "brz rebase-todo", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzRebaseTodo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "rebase-todo" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzRebaseTodo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzRebaseTodo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzRebaseTodo)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzRebaseTodo)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzRebaseTodo)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzRebaseTodo)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzRebaseTodo)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzRebaseTodo)
		return made({ "--verbose" }, {})
	end
	M.rebase_todo = command
end

--: OfBrzReconcile = { is = "brz reconcile", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzReconcile, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzReconcile)
		return { is = "brz reconcile", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzReconcile))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "reconcile" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzReconcile)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzReconcile)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzReconcile)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzReconcile)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzReconcile)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzReconcile)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzReconcile)
		return made({ "--verbose" }, {})
	end
	M.reconcile = command
end

--: OfBrzReconfigure = { is = "brz reconfigure", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzReconfigure, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzReconfigure)
		return { is = "brz reconfigure", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzReconfigure))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "reconfigure" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzReconfigure)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzReconfigure)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzReconfigure)
		return made({ words.checked_text(value) }, {})
	end
	function command.bind_to(value)
		--: is(value, String)
		--: returns(OfBrzReconfigure)
		return made({ "--bind-to=" .. words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfBrzReconfigure)
		return made({ "--force" }, {})
	end
	function command.help()
		--: returns(OfBrzReconfigure)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzReconfigure)
		return made({ "--quiet" }, {})
	end
	function command.stacked_on(value)
		--: is(value, String)
		--: returns(OfBrzReconfigure)
		return made({ "--stacked-on=" .. words.checked_text(value) }, {  })
	end
	function command.unstacked()
		--: returns(OfBrzReconfigure)
		return made({ "--unstacked" }, {})
	end
	function command.usage()
		--: returns(OfBrzReconfigure)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzReconfigure)
		return made({ "--verbose" }, {})
	end
	function command.with_no_trees()
		--: returns(OfBrzReconfigure)
		return made({ "--with-no-trees" }, {})
	end
	function command.with_trees()
		--: returns(OfBrzReconfigure)
		return made({ "--with-trees" }, {})
	end
	function command.standalone()
		--: returns(OfBrzReconfigure)
		return made({ "--standalone" }, {})
	end
	function command.use_shared()
		--: returns(OfBrzReconfigure)
		return made({ "--use-shared" }, {})
	end
	function command.branch()
		--: returns(OfBrzReconfigure)
		return made({ "--branch" }, {})
	end
	function command.checkout()
		--: returns(OfBrzReconfigure)
		return made({ "--checkout" }, {})
	end
	function command.lightweight_checkout()
		--: returns(OfBrzReconfigure)
		return made({ "--lightweight-checkout" }, {})
	end
	function command.tree()
		--: returns(OfBrzReconfigure)
		return made({ "--tree" }, {})
	end
	M.reconfigure = command
end

--: OfBrzRemerge = { is = "brz remerge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzRemerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzRemerge)
		return { is = "brz remerge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzRemerge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "remerge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzRemerge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzRemerge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzRemerge)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzRemerge)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzRemerge)
		return made({ "--quiet" }, {})
	end
	function command.reprocess()
		--: returns(OfBrzRemerge)
		return made({ "--reprocess" }, {})
	end
	function command.show_base()
		--: returns(OfBrzRemerge)
		return made({ "--show-base" }, {})
	end
	function command.usage()
		--: returns(OfBrzRemerge)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzRemerge)
		return made({ "--verbose" }, {})
	end
	function command.merge_type(value)
		--: is(value, String)
		--: returns(OfBrzRemerge)
		return made({ "--merge-type=" .. words.checked_text(value) }, {  })
	end
	function command.diff3()
		--: returns(OfBrzRemerge)
		return made({ "--diff3" }, {})
	end
	function command.lca()
		--: returns(OfBrzRemerge)
		return made({ "--lca" }, {})
	end
	function command.merge3()
		--: returns(OfBrzRemerge)
		return made({ "--merge3" }, {})
	end
	function command.weave()
		--: returns(OfBrzRemerge)
		return made({ "--weave" }, {})
	end
	M.remerge = command
end

--: OfBrzRemove = { is = "brz remove", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzRemove)
		return { is = "brz remove", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzRemove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "remove" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzRemove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzRemove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzRemove)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzRemove)
		return made({ "--help" }, {})
	end
	function command.new()
		--: returns(OfBrzRemove)
		return made({ "--new" }, {})
	end
	function command.quiet()
		--: returns(OfBrzRemove)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzRemove)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzRemove)
		return made({ "--verbose" }, {})
	end
	function command.keep()
		--: returns(OfBrzRemove)
		return made({ "--keep" }, {})
	end
	function command.no_backup()
		--: returns(OfBrzRemove)
		return made({ "--no-backup" }, {})
	end
	function command.safe()
		--: returns(OfBrzRemove)
		return made({ "--safe" }, {})
	end
	M.remove = command
end

--: OfBrzRemoveBranch = { is = "brz remove-branch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzRemoveBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzRemoveBranch)
		return { is = "brz remove-branch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzRemoveBranch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "remove-branch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzRemoveBranch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzRemoveBranch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzRemoveBranch)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzRemoveBranch)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfBrzRemoveBranch)
		return made({ "--force" }, {})
	end
	function command.help()
		--: returns(OfBrzRemoveBranch)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzRemoveBranch)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzRemoveBranch)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzRemoveBranch)
		return made({ "--verbose" }, {})
	end
	M.remove_branch = command
end

--: OfBrzRemoveTree = { is = "brz remove-tree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzRemoveTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzRemoveTree)
		return { is = "brz remove-tree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzRemoveTree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "remove-tree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzRemoveTree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzRemoveTree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzRemoveTree)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfBrzRemoveTree)
		return made({ "--force" }, {})
	end
	function command.help()
		--: returns(OfBrzRemoveTree)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzRemoveTree)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzRemoveTree)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzRemoveTree)
		return made({ "--verbose" }, {})
	end
	M.remove_tree = command
end

--: OfBrzRenames = { is = "brz renames", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzRenames, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzRenames)
		return { is = "brz renames", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzRenames))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "renames" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzRenames)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzRenames)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzRenames)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzRenames)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzRenames)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzRenames)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzRenames)
		return made({ "--verbose" }, {})
	end
	M.renames = command
end

--: OfBrzResolve = { is = "brz resolve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzResolve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzResolve)
		return { is = "brz resolve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzResolve))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "resolve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzResolve)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzResolve)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzResolve)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfBrzResolve)
		return made({ "--all" }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzResolve)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzResolve)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzResolve)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzResolve)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzResolve)
		return made({ "--verbose" }, {})
	end
	function command.action(value)
		--: is(value, String)
		--: returns(OfBrzResolve)
		return made({ "--action=" .. words.checked_text(value) }, {  })
	end
	function command.auto()
		--: returns(OfBrzResolve)
		return made({ "--auto" }, {})
	end
	function command.done()
		--: returns(OfBrzResolve)
		return made({ "--done" }, {})
	end
	function command.take_other()
		--: returns(OfBrzResolve)
		return made({ "--take-other" }, {})
	end
	function command.take_this()
		--: returns(OfBrzResolve)
		return made({ "--take-this" }, {})
	end
	M.resolve = command
end

--: OfBrzRevert = { is = "brz revert", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzRevert)
		return { is = "brz revert", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzRevert))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "revert" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzRevert)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzRevert)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzRevert)
		return made({ words.checked_text(value) }, {})
	end
	function command.forget_merges()
		--: returns(OfBrzRevert)
		return made({ "--forget-merges" }, {})
	end
	function command.help()
		--: returns(OfBrzRevert)
		return made({ "--help" }, {})
	end
	function command.no_backup()
		--: returns(OfBrzRevert)
		return made({ "--no-backup" }, {})
	end
	function command.quiet()
		--: returns(OfBrzRevert)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzRevert)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzRevert)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzRevert)
		return made({ "--verbose" }, {})
	end
	M.revert = command
end

--: OfBrzRevno = { is = "brz revno", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzRevno, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzRevno)
		return { is = "brz revno", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzRevno))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "revno" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzRevno)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzRevno)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzRevno)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzRevno)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzRevno)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzRevno)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.tree()
		--: returns(OfBrzRevno)
		return made({ "--tree" }, {})
	end
	function command.usage()
		--: returns(OfBrzRevno)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzRevno)
		return made({ "--verbose" }, {})
	end
	M.revno = command
end

--: OfBrzRoot = { is = "brz root", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzRoot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzRoot)
		return { is = "brz root", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzRoot))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "root" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzRoot)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzRoot)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzRoot)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzRoot)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzRoot)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzRoot)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzRoot)
		return made({ "--verbose" }, {})
	end
	M.root = command
end

--: OfBrzSend = { is = "brz send", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzSend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzSend)
		return { is = "brz send", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzSend))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "send" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzSend)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzSend)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzSend)
		return made({ words.checked_text(value) }, {})
	end
	function command.body(value)
		--: is(value, String)
		--: returns(OfBrzSend)
		return made({ "--body=" .. words.checked_text(value) }, {  })
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfBrzSend)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfBrzSend)
		return made({ "--from=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzSend)
		return made({ "--help" }, {})
	end
	function command.mail_to(value)
		--: is(value, String)
		--: returns(OfBrzSend)
		return made({ "--mail-to=" .. words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfBrzSend)
		return made({ "--message=" .. words.checked_text(value) }, {  })
	end
	function command.no_bundle()
		--: returns(OfBrzSend)
		return made({ "--no-bundle" }, {})
	end
	function command.no_patch()
		--: returns(OfBrzSend)
		return made({ "--no-patch" }, {})
	end
	function command.output(value)
		--: is(value, String)
		--: returns(OfBrzSend)
		return made({ "--output=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfBrzSend)
		return made({ "--quiet" }, {})
	end
	function command.remember()
		--: returns(OfBrzSend)
		return made({ "--remember" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzSend)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.strict()
		--: returns(OfBrzSend)
		return made({ "--strict" }, {})
	end
	function command.usage()
		--: returns(OfBrzSend)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzSend)
		return made({ "--verbose" }, {})
	end
	M.send = command
end

--: OfBrzServe = { is = "brz serve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzServe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzServe)
		return { is = "brz serve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzServe))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "serve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzServe)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzServe)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzServe)
		return made({ words.checked_text(value) }, {})
	end
	function command.allow_writes()
		--: returns(OfBrzServe)
		return made({ "--allow-writes" }, {})
	end
	function command.client_timeout(value)
		--: is(value, String)
		--: returns(OfBrzServe)
		return made({ "--client-timeout=" .. words.checked_text(value) }, {  })
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzServe)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzServe)
		return made({ "--help" }, {})
	end
	function command.inet()
		--: returns(OfBrzServe)
		return made({ "--inet" }, {})
	end
	function command.listen(value)
		--: is(value, String)
		--: returns(OfBrzServe)
		return made({ "--listen=" .. words.checked_text(value) }, {  })
	end
	function command.port(value)
		--: is(value, String)
		--: returns(OfBrzServe)
		return made({ "--port=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfBrzServe)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzServe)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzServe)
		return made({ "--verbose" }, {})
	end
	function command.protocol(value)
		--: is(value, String)
		--: returns(OfBrzServe)
		return made({ "--protocol=" .. words.checked_text(value) }, {  })
	end
	function command.bzr()
		--: returns(OfBrzServe)
		return made({ "--bzr" }, {})
	end
	function command.git()
		--: returns(OfBrzServe)
		return made({ "--git" }, {})
	end
	function command.git_receive_pack()
		--: returns(OfBrzServe)
		return made({ "--git-receive-pack" }, {})
	end
	function command.git_upload_pack()
		--: returns(OfBrzServe)
		return made({ "--git-upload-pack" }, {})
	end
	M.serve = command
end

--: OfBrzShelve = { is = "brz shelve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzShelve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzShelve)
		return { is = "brz shelve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzShelve))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "shelve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzShelve)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzShelve)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzShelve)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfBrzShelve)
		return made({ "--all" }, {})
	end
	function command.destroy()
		--: returns(OfBrzShelve)
		return made({ "--destroy" }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzShelve)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzShelve)
		return made({ "--help" }, {})
	end
	function command.list()
		--: returns(OfBrzShelve)
		return made({ "--list" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfBrzShelve)
		return made({ "--message=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfBrzShelve)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzShelve)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzShelve)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzShelve)
		return made({ "--verbose" }, {})
	end
	function command.plain()
		--: returns(OfBrzShelve)
		return made({ "--plain" }, {})
	end
	M.shelve = command
end

--: OfBrzSignMyCommits = { is = "brz sign-my-commits", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzSignMyCommits, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzSignMyCommits)
		return { is = "brz sign-my-commits", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzSignMyCommits))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "sign-my-commits" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzSignMyCommits)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzSignMyCommits)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzSignMyCommits)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfBrzSignMyCommits)
		return made({ "--dry-run" }, {})
	end
	function command.help()
		--: returns(OfBrzSignMyCommits)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzSignMyCommits)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzSignMyCommits)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzSignMyCommits)
		return made({ "--verbose" }, {})
	end
	M.sign_my_commits = command
end

--: OfBrzSplit = { is = "brz split", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzSplit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzSplit)
		return { is = "brz split", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzSplit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "split" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzSplit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzSplit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzSplit)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzSplit)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzSplit)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzSplit)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzSplit)
		return made({ "--verbose" }, {})
	end
	M.split = command
end

--: OfBrzStatus = { is = "brz status", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzStatus)
		return { is = "brz status", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzStatus))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "status" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzStatus)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzStatus)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzStatus)
		return made({ words.checked_text(value) }, {})
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfBrzStatus)
		return made({ "--change=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzStatus)
		return made({ "--help" }, {})
	end
	function command.no_classify()
		--: returns(OfBrzStatus)
		return made({ "--no-classify" }, {})
	end
	function command.no_pending()
		--: returns(OfBrzStatus)
		return made({ "--no-pending" }, {})
	end
	function command.quiet()
		--: returns(OfBrzStatus)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzStatus)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.short()
		--: returns(OfBrzStatus)
		return made({ "--short" }, {})
	end
	function command.show_ids()
		--: returns(OfBrzStatus)
		return made({ "--show-ids" }, {})
	end
	function command.usage()
		--: returns(OfBrzStatus)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzStatus)
		return made({ "--verbose" }, {})
	end
	function command.versioned()
		--: returns(OfBrzStatus)
		return made({ "--versioned" }, {})
	end
	M.status = command
end

--: OfBrzSwitch = { is = "brz switch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzSwitch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzSwitch)
		return { is = "brz switch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzSwitch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "switch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzSwitch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzSwitch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzSwitch)
		return made({ words.checked_text(value) }, {})
	end
	function command.create_branch()
		--: returns(OfBrzSwitch)
		return made({ "--create-branch" }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzSwitch)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfBrzSwitch)
		return made({ "--force" }, {})
	end
	function command.help()
		--: returns(OfBrzSwitch)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzSwitch)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzSwitch)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.store()
		--: returns(OfBrzSwitch)
		return made({ "--store" }, {})
	end
	function command.usage()
		--: returns(OfBrzSwitch)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzSwitch)
		return made({ "--verbose" }, {})
	end
	M.switch = command
end

--: OfBrzTag = { is = "brz tag", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzTag)
		return { is = "brz tag", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzTag))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "tag" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzTag)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzTag)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzTag)
		return made({ words.checked_text(value) }, {})
	end
	function command.delete()
		--: returns(OfBrzTag)
		return made({ "--delete" }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzTag)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfBrzTag)
		return made({ "--force" }, {})
	end
	function command.help()
		--: returns(OfBrzTag)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzTag)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzTag)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzTag)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzTag)
		return made({ "--verbose" }, {})
	end
	M.tag = command
end

--: OfBrzTags = { is = "brz tags", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzTags, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzTags)
		return { is = "brz tags", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzTags))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "tags" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzTags)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzTags)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzTags)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzTags)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzTags)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzTags)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzTags)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.show_ids()
		--: returns(OfBrzTags)
		return made({ "--show-ids" }, {})
	end
	function command.sort(value)
		--: is(value, String)
		--: returns(OfBrzTags)
		return made({ "--sort=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzTags)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzTags)
		return made({ "--verbose" }, {})
	end
	M.tags = command
end

--: OfBrzTestament = { is = "brz testament", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzTestament, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzTestament)
		return { is = "brz testament", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzTestament))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "testament" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzTestament)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzTestament)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzTestament)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzTestament)
		return made({ "--help" }, {})
	end
	function command.long()
		--: returns(OfBrzTestament)
		return made({ "--long" }, {})
	end
	function command.quiet()
		--: returns(OfBrzTestament)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzTestament)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.strict()
		--: returns(OfBrzTestament)
		return made({ "--strict" }, {})
	end
	function command.usage()
		--: returns(OfBrzTestament)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzTestament)
		return made({ "--verbose" }, {})
	end
	M.testament = command
end

--: OfBrzUnbind = { is = "brz unbind", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzUnbind, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzUnbind)
		return { is = "brz unbind", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzUnbind))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "unbind" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzUnbind)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzUnbind)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzUnbind)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzUnbind)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzUnbind)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzUnbind)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzUnbind)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzUnbind)
		return made({ "--verbose" }, {})
	end
	M.unbind = command
end

--: OfBrzUncommit = { is = "brz uncommit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzUncommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzUncommit)
		return { is = "brz uncommit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzUncommit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "uncommit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzUncommit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzUncommit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzUncommit)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfBrzUncommit)
		return made({ "--dry-run" }, {})
	end
	function command.force()
		--: returns(OfBrzUncommit)
		return made({ "--force" }, {})
	end
	function command.help()
		--: returns(OfBrzUncommit)
		return made({ "--help" }, {})
	end
	function command.keep_tags()
		--: returns(OfBrzUncommit)
		return made({ "--keep-tags" }, {})
	end
	function command.local_()
		--: returns(OfBrzUncommit)
		return made({ "--local" }, {})
	end
	function command.quiet()
		--: returns(OfBrzUncommit)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzUncommit)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzUncommit)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzUncommit)
		return made({ "--verbose" }, {})
	end
	M.uncommit = command
end

--: OfBrzUnshelve = { is = "brz unshelve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzUnshelve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzUnshelve)
		return { is = "brz unshelve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzUnshelve))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "unshelve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzUnshelve)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzUnshelve)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzUnshelve)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzUnshelve)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzUnshelve)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzUnshelve)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzUnshelve)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzUnshelve)
		return made({ "--verbose" }, {})
	end
	function command.apply()
		--: returns(OfBrzUnshelve)
		return made({ "--apply" }, {})
	end
	function command.delete_only()
		--: returns(OfBrzUnshelve)
		return made({ "--delete-only" }, {})
	end
	function command.dry_run()
		--: returns(OfBrzUnshelve)
		return made({ "--dry-run" }, {})
	end
	function command.keep()
		--: returns(OfBrzUnshelve)
		return made({ "--keep" }, {})
	end
	function command.preview()
		--: returns(OfBrzUnshelve)
		return made({ "--preview" }, {})
	end
	M.unshelve = command
end

--: OfBrzUpdate = { is = "brz update", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzUpdate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzUpdate)
		return { is = "brz update", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzUpdate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "update" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzUpdate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzUpdate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzUpdate)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzUpdate)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzUpdate)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzUpdate)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.show_base()
		--: returns(OfBrzUpdate)
		return made({ "--show-base" }, {})
	end
	function command.usage()
		--: returns(OfBrzUpdate)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzUpdate)
		return made({ "--verbose" }, {})
	end
	M.update = command
end

--: OfBrzUpgrade = { is = "brz upgrade", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzUpgrade, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzUpgrade)
		return { is = "brz upgrade", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzUpgrade))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "upgrade" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzUpgrade)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzUpgrade)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzUpgrade)
		return made({ words.checked_text(value) }, {})
	end
	function command.clean()
		--: returns(OfBrzUpgrade)
		return made({ "--clean" }, {})
	end
	function command.dry_run()
		--: returns(OfBrzUpgrade)
		return made({ "--dry-run" }, {})
	end
	function command.help()
		--: returns(OfBrzUpgrade)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzUpgrade)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzUpgrade)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzUpgrade)
		return made({ "--verbose" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfBrzUpgrade)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command._2a()
		--: returns(OfBrzUpgrade)
		return made({ "--2a" }, {})
	end
	function command.bzr()
		--: returns(OfBrzUpgrade)
		return made({ "--bzr" }, {})
	end
	function command.default()
		--: returns(OfBrzUpgrade)
		return made({ "--default" }, {})
	end
	function command.git()
		--: returns(OfBrzUpgrade)
		return made({ "--git" }, {})
	end
	function command.git_bare()
		--: returns(OfBrzUpgrade)
		return made({ "--git-bare" }, {})
	end
	M.upgrade = command
end

--: OfBrzUpload = { is = "brz upload", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzUpload, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzUpload)
		return { is = "brz upload", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzUpload))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "upload" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzUpload)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzUpload)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzUpload)
		return made({ words.checked_text(value) }, {})
	end
	function command.auto()
		--: returns(OfBrzUpload)
		return made({ "--auto" }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzUpload)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.full()
		--: returns(OfBrzUpload)
		return made({ "--full" }, {})
	end
	function command.help()
		--: returns(OfBrzUpload)
		return made({ "--help" }, {})
	end
	function command.overwrite()
		--: returns(OfBrzUpload)
		return made({ "--overwrite" }, {})
	end
	function command.quiet()
		--: returns(OfBrzUpload)
		return made({ "--quiet" }, {})
	end
	function command.remember()
		--: returns(OfBrzUpload)
		return made({ "--remember" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzUpload)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzUpload)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzUpload)
		return made({ "--verbose" }, {})
	end
	M.upload = command
end

--: OfBrzVerifySignatures = { is = "brz verify-signatures", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzVerifySignatures, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzVerifySignatures)
		return { is = "brz verify-signatures", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzVerifySignatures))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "verify-signatures" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzVerifySignatures)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzVerifySignatures)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzVerifySignatures)
		return made({ words.checked_text(value) }, {})
	end
	function command.acceptable_keys(value)
		--: is(value, String)
		--: returns(OfBrzVerifySignatures)
		return made({ "--acceptable-keys=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzVerifySignatures)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzVerifySignatures)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzVerifySignatures)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzVerifySignatures)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzVerifySignatures)
		return made({ "--verbose" }, {})
	end
	M.verify_signatures = command
end

--: OfBrzVersion = { is = "brz version", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzVersion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzVersion)
		return { is = "brz version", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzVersion))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "version" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzVersion)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzVersion)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzVersion)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfBrzVersion)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzVersion)
		return made({ "--quiet" }, {})
	end
	function command.short()
		--: returns(OfBrzVersion)
		return made({ "--short" }, {})
	end
	function command.usage()
		--: returns(OfBrzVersion)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzVersion)
		return made({ "--verbose" }, {})
	end
	M.version = command
end

--: OfBrzVersionInfo = { is = "brz version-info", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzVersionInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzVersionInfo)
		return { is = "brz version-info", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzVersionInfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "version-info" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzVersionInfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzVersionInfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzVersionInfo)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfBrzVersionInfo)
		return made({ "--all" }, {})
	end
	function command.check_clean()
		--: returns(OfBrzVersionInfo)
		return made({ "--check-clean" }, {})
	end
	function command.help()
		--: returns(OfBrzVersionInfo)
		return made({ "--help" }, {})
	end
	function command.include_file_revisions()
		--: returns(OfBrzVersionInfo)
		return made({ "--include-file-revisions" }, {})
	end
	function command.include_history()
		--: returns(OfBrzVersionInfo)
		return made({ "--include-history" }, {})
	end
	function command.quiet()
		--: returns(OfBrzVersionInfo)
		return made({ "--quiet" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfBrzVersionInfo)
		return made({ "--revision=" .. words.checked_text(value) }, {  })
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfBrzVersionInfo)
		return made({ "--template=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzVersionInfo)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzVersionInfo)
		return made({ "--verbose" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfBrzVersionInfo)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command.custom()
		--: returns(OfBrzVersionInfo)
		return made({ "--custom" }, {})
	end
	function command.python()
		--: returns(OfBrzVersionInfo)
		return made({ "--python" }, {})
	end
	function command.rio()
		--: returns(OfBrzVersionInfo)
		return made({ "--rio" }, {})
	end
	function command.yaml()
		--: returns(OfBrzVersionInfo)
		return made({ "--yaml" }, {})
	end
	M.version_info = command
end

--: OfBrzVersionInfoVersionInfo = { is = "brz version-info version-info", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzVersionInfoVersionInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzVersionInfoVersionInfo)
		return { is = "brz version-info version-info", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzVersionInfoVersionInfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "version-info", "version-info" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzVersionInfoVersionInfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzVersionInfoVersionInfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzVersionInfoVersionInfo)
		return made({ words.checked_text(value) }, {})
	end
	function command.custom()
		--: returns(OfBrzVersionInfoVersionInfo)
		return made({ "--custom" }, {})
	end
	function command.template(value)
		--: is(value, String)
		--: returns(OfBrzVersionInfoVersionInfo)
		return made({ "--template=" .. words.checked_text(value) }, {  })
	end
	M.version_info_version_info = command
end

--: OfBrzView = { is = "brz view", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzView, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzView)
		return { is = "brz view", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzView))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "view" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzView)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzView)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzView)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfBrzView)
		return made({ "--all" }, {})
	end
	function command.delete()
		--: returns(OfBrzView)
		return made({ "--delete" }, {})
	end
	function command.help()
		--: returns(OfBrzView)
		return made({ "--help" }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfBrzView)
		return made({ "--name=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfBrzView)
		return made({ "--quiet" }, {})
	end
	function command.switch(value)
		--: is(value, String)
		--: returns(OfBrzView)
		return made({ "--switch=" .. words.checked_text(value) }, {  })
	end
	function command.usage()
		--: returns(OfBrzView)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzView)
		return made({ "--verbose" }, {})
	end
	M.view = command
end

--: OfBrzWebOpen = { is = "brz web-open", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzWebOpen, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzWebOpen)
		return { is = "brz web-open", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzWebOpen))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "web-open" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzWebOpen)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzWebOpen)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzWebOpen)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfBrzWebOpen)
		return made({ "--dry-run" }, {})
	end
	function command.help()
		--: returns(OfBrzWebOpen)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzWebOpen)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzWebOpen)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzWebOpen)
		return made({ "--verbose" }, {})
	end
	M.web_open = command
end

--: OfBrzWhoami = { is = "brz whoami", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzWhoami, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzWhoami)
		return { is = "brz whoami", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzWhoami))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "whoami" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzWhoami)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzWhoami)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzWhoami)
		return made({ words.checked_text(value) }, {})
	end
	function command.branch()
		--: returns(OfBrzWhoami)
		return made({ "--branch" }, {})
	end
	function command.directory(value)
		--: is(value, String)
		--: returns(OfBrzWhoami)
		return made({ "--directory=" .. words.checked_text(value) }, {  })
	end
	function command.email()
		--: returns(OfBrzWhoami)
		return made({ "--email" }, {})
	end
	function command.help()
		--: returns(OfBrzWhoami)
		return made({ "--help" }, {})
	end
	function command.quiet()
		--: returns(OfBrzWhoami)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzWhoami)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzWhoami)
		return made({ "--verbose" }, {})
	end
	M.whoami = command
end

--: OfBrzZshCompletion = { is = "brz zsh-completion", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBrzZshCompletion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBrzZshCompletion)
		return { is = "brz zsh-completion", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBrzZshCompletion))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("brz", { "zsh-completion" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBrzZshCompletion)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBrzZshCompletion)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBrzZshCompletion)
		return made({ words.checked_text(value) }, {})
	end
	function command.function_name(value)
		--: is(value, String)
		--: returns(OfBrzZshCompletion)
		return made({ "--function-name=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBrzZshCompletion)
		return made({ "--help" }, {})
	end
	function command.plugin(value)
		--: is(value, String)
		--: returns(OfBrzZshCompletion)
		return made({ "--plugin=" .. words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfBrzZshCompletion)
		return made({ "--quiet" }, {})
	end
	function command.usage()
		--: returns(OfBrzZshCompletion)
		return made({ "--usage" }, {})
	end
	function command.verbose()
		--: returns(OfBrzZshCompletion)
		return made({ "--verbose" }, {})
	end
	M.zsh_completion = command
end

return M
