-- Made by lua/commands/from_manuals/write_lua.lua from 19 sources, tmsu copy.help to tmsu values.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfTmsu = { is = "tmsu", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsu, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsu)
		return { is = "tmsu", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsu))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsu)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsu)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsu)
		return made({ words.checked_text(value) }, {})
	end
	function command.database(value)
		--: is(value, Place)
		--: returns(OfTmsu)
		return made({ "--database", value.path }, { value })
	end
	function command.color(value)
		--: is(value, String)
		--: returns(OfTmsu)
		return made({ "--color", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfTmsu)
		return made({ "--verbose" }, {})
	end
	function command.help()
		--: returns(OfTmsu)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfTmsu)
		return made({ "--version" }, {})
	end
	M.itself = command
end

--: OfTmsuCopy = { is = "tmsu copy", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuCopy, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuCopy)
		return { is = "tmsu copy", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuCopy))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "copy" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuCopy)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuCopy)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuCopy)
		return made({ words.checked_text(value) }, {})
	end
	M.copy = command
end

--: OfTmsuDelete = { is = "tmsu delete", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuDelete)
		return { is = "tmsu delete", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuDelete))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "delete" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuDelete)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuDelete)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuDelete)
		return made({ words.checked_text(value) }, {})
	end
	function command.value()
		--: returns(OfTmsuDelete)
		return made({ "--value" }, {})
	end
	M.delete = command
end

--: OfTmsuDupes = { is = "tmsu dupes", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuDupes, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuDupes)
		return { is = "tmsu dupes", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuDupes))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "dupes" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuDupes)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuDupes)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuDupes)
		return made({ words.checked_text(value) }, {})
	end
	function command.recursive()
		--: returns(OfTmsuDupes)
		return made({ "--recursive" }, {})
	end
	M.dupes = command
end

--: OfTmsuFiles = { is = "tmsu files", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuFiles)
		return { is = "tmsu files", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuFiles))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "files" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuFiles)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuFiles)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuFiles)
		return made({ words.checked_text(value) }, {})
	end
	function command.path_(value)
		--: is(value, Place)
		--: returns(OfTmsuFiles)
		return made({ "--path", value.path }, { value })
	end
	function command.sort(value)
		--: is(value, String)
		--: returns(OfTmsuFiles)
		return made({ "--sort", words.checked_text(value) }, {  })
	end
	function command.directory()
		--: returns(OfTmsuFiles)
		return made({ "--directory" }, {})
	end
	function command.file()
		--: returns(OfTmsuFiles)
		return made({ "--file" }, {})
	end
	function command.print0()
		--: returns(OfTmsuFiles)
		return made({ "--print0" }, {})
	end
	function command.count()
		--: returns(OfTmsuFiles)
		return made({ "--count" }, {})
	end
	function command.explicit()
		--: returns(OfTmsuFiles)
		return made({ "--explicit" }, {})
	end
	function command.ignore_case()
		--: returns(OfTmsuFiles)
		return made({ "--ignore-case" }, {})
	end
	M.files = command
end

--: OfTmsuImply = { is = "tmsu imply", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuImply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuImply)
		return { is = "tmsu imply", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuImply))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "imply" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuImply)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuImply)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuImply)
		return made({ words.checked_text(value) }, {})
	end
	function command.delete()
		--: returns(OfTmsuImply)
		return made({ "--delete" }, {})
	end
	M.imply = command
end

--: OfTmsuInfo = { is = "tmsu info", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuInfo)
		return { is = "tmsu info", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuInfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "info" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuInfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuInfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuInfo)
		return made({ words.checked_text(value) }, {})
	end
	function command.stats()
		--: returns(OfTmsuInfo)
		return made({ "--stats" }, {})
	end
	function command.usage()
		--: returns(OfTmsuInfo)
		return made({ "--usage" }, {})
	end
	M.info = command
end

--: OfTmsuInit = { is = "tmsu init", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuInit)
		return { is = "tmsu init", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuInit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "init" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuInit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuInit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuInit)
		return made({ words.checked_text(value) }, {})
	end
	M.init = command
end

--: OfTmsuMerge = { is = "tmsu merge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuMerge)
		return { is = "tmsu merge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuMerge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "merge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuMerge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuMerge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuMerge)
		return made({ words.checked_text(value) }, {})
	end
	function command.value()
		--: returns(OfTmsuMerge)
		return made({ "--value" }, {})
	end
	M.merge = command
end

--: OfTmsuMount = { is = "tmsu mount", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuMount, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuMount)
		return { is = "tmsu mount", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuMount))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "mount" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuMount)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuMount)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuMount)
		return made({ words.checked_text(value) }, {})
	end
	function command.options()
		--: returns(OfTmsuMount)
		return made({ "--options" }, {})
	end
	M.mount = command
end

--: OfTmsuRename = { is = "tmsu rename", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuRename)
		return { is = "tmsu rename", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuRename))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "rename" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuRename)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuRename)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuRename)
		return made({ words.checked_text(value) }, {})
	end
	function command.value()
		--: returns(OfTmsuRename)
		return made({ "--value" }, {})
	end
	M.rename = command
end

--: OfTmsuRepair = { is = "tmsu repair", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuRepair, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuRepair)
		return { is = "tmsu repair", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuRepair))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "repair" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuRepair)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuRepair)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuRepair)
		return made({ words.checked_text(value) }, {})
	end
	function command.path_(value)
		--: is(value, Place)
		--: returns(OfTmsuRepair)
		return made({ "--path", value.path }, { value })
	end
	function command.manual()
		--: returns(OfTmsuRepair)
		return made({ "--manual" }, {})
	end
	function command.pretend()
		--: returns(OfTmsuRepair)
		return made({ "--pretend" }, {})
	end
	function command.remove()
		--: returns(OfTmsuRepair)
		return made({ "--remove" }, {})
	end
	function command.unmodified()
		--: returns(OfTmsuRepair)
		return made({ "--unmodified" }, {})
	end
	function command.rationalize()
		--: returns(OfTmsuRepair)
		return made({ "--rationalize" }, {})
	end
	M.repair = command
end

--: OfTmsuStatus = { is = "tmsu status", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuStatus)
		return { is = "tmsu status", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuStatus))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "status" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuStatus)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuStatus)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuStatus)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory()
		--: returns(OfTmsuStatus)
		return made({ "--directory" }, {})
	end
	function command.no_dereference()
		--: returns(OfTmsuStatus)
		return made({ "--no-dereference" }, {})
	end
	M.status = command
end

--: OfTmsuTag = { is = "tmsu tag", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuTag)
		return { is = "tmsu tag", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuTag))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "tag" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuTag)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuTag)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuTag)
		return made({ words.checked_text(value) }, {})
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfTmsuTag)
		return made({ "--tags", words.checked_text(value) }, {  })
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfTmsuTag)
		return made({ "--from", words.checked_text(value) }, {  })
	end
	function command.where(value)
		--: is(value, String)
		--: returns(OfTmsuTag)
		return made({ "--where", words.checked_text(value) }, {  })
	end
	function command.create(value)
		--: is(value, String)
		--: returns(OfTmsuTag)
		return made({ "--create", words.checked_text(value) }, {  })
	end
	function command.recursive()
		--: returns(OfTmsuTag)
		return made({ "--recursive" }, {})
	end
	function command.include_hidden()
		--: returns(OfTmsuTag)
		return made({ "--include-hidden" }, {})
	end
	function command.explicit()
		--: returns(OfTmsuTag)
		return made({ "--explicit" }, {})
	end
	function command.force()
		--: returns(OfTmsuTag)
		return made({ "--force" }, {})
	end
	function command.no_dereference()
		--: returns(OfTmsuTag)
		return made({ "--no-dereference" }, {})
	end
	M.tag = command
end

--: OfTmsuTags = { is = "tmsu tags", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuTags, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuTags)
		return { is = "tmsu tags", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuTags))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "tags" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuTags)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuTags)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuTags)
		return made({ words.checked_text(value) }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfTmsuTags)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.count()
		--: returns(OfTmsuTags)
		return made({ "--count" }, {})
	end
	function command._1()
		--: returns(OfTmsuTags)
		return made({ "-1" }, {})
	end
	function command.explicit()
		--: returns(OfTmsuTags)
		return made({ "--explicit" }, {})
	end
	function command.no_dereference()
		--: returns(OfTmsuTags)
		return made({ "--no-dereference" }, {})
	end
	function command.value()
		--: returns(OfTmsuTags)
		return made({ "--value" }, {})
	end
	M.tags = command
end

--: OfTmsuUnmount = { is = "tmsu unmount", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuUnmount, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuUnmount)
		return { is = "tmsu unmount", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuUnmount))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "unmount" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuUnmount)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuUnmount)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuUnmount)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfTmsuUnmount)
		return made({ "--all" }, {})
	end
	function command.all_()
		--: returns(OfTmsuUnmount)
		return made({ "--all" }, {})
	end
	M.unmount = command
end

--: OfTmsuUntag = { is = "tmsu untag", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuUntag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuUntag)
		return { is = "tmsu untag", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuUntag))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "untag" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuUntag)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuUntag)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuUntag)
		return made({ words.checked_text(value) }, {})
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfTmsuUntag)
		return made({ "--tags", words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfTmsuUntag)
		return made({ "--all" }, {})
	end
	function command.recursive()
		--: returns(OfTmsuUntag)
		return made({ "--recursive" }, {})
	end
	function command.no_dereference()
		--: returns(OfTmsuUntag)
		return made({ "--no-dereference" }, {})
	end
	M.untag = command
end

--: OfTmsuUntagged = { is = "tmsu untagged", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuUntagged, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuUntagged)
		return { is = "tmsu untagged", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuUntagged))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "untagged" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuUntagged)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuUntagged)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuUntagged)
		return made({ words.checked_text(value) }, {})
	end
	function command.directory()
		--: returns(OfTmsuUntagged)
		return made({ "--directory" }, {})
	end
	function command.count()
		--: returns(OfTmsuUntagged)
		return made({ "--count" }, {})
	end
	function command.no_dereference()
		--: returns(OfTmsuUntagged)
		return made({ "--no-dereference" }, {})
	end
	M.untagged = command
end

--: OfTmsuValues = { is = "tmsu values", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTmsuValues, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTmsuValues)
		return { is = "tmsu values", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTmsuValues))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tmsu", { "values" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTmsuValues)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTmsuValues)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTmsuValues)
		return made({ words.checked_text(value) }, {})
	end
	function command.count()
		--: returns(OfTmsuValues)
		return made({ "--count" }, {})
	end
	function command._1()
		--: returns(OfTmsuValues)
		return made({ "-1" }, {})
	end
	M.values = command
end

return M
