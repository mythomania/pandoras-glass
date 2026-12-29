-- Made by lua/commands/from_manuals/typed.lua from 19 sources, tmsu copy.help to tmsu values.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfTmsu = { is = "tmsu", words = List(String), places = List(Place) }
--: extends(OfTmsu, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsu })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", {  }, list)
	 end
	--: is_function(command.call, { List(OfTmsu) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsu })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsu })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsu })
	function command.database(value) return made({ "--database", value.path }, { value }) end
	--: is_function(command.database, { Place }, { OfTmsu })
	function command.color(value) return made({ "--color", words.text(value) }, {  }) end
	--: is_function(command.color, { String }, { OfTmsu })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfTmsu })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfTmsu })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfTmsu })
	M.itself = command
end

--: OfTmsuCopy = { is = "tmsu copy", words = List(String), places = List(Place) }
--: extends(OfTmsuCopy, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu copy", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuCopy })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "copy" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuCopy) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuCopy })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuCopy })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuCopy })
	M.copy = command
end

--: OfTmsuDelete = { is = "tmsu delete", words = List(String), places = List(Place) }
--: extends(OfTmsuDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu delete", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuDelete })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "delete" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuDelete) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuDelete })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuDelete })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuDelete })
	function command.value() return made({ "--value" }, {}) end
	--: is_function(command.value, {  }, { OfTmsuDelete })
	M.delete = command
end

--: OfTmsuDupes = { is = "tmsu dupes", words = List(String), places = List(Place) }
--: extends(OfTmsuDupes, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu dupes", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuDupes })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "dupes" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuDupes) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuDupes })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuDupes })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuDupes })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfTmsuDupes })
	M.dupes = command
end

--: OfTmsuFiles = { is = "tmsu files", words = List(String), places = List(Place) }
--: extends(OfTmsuFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu files", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuFiles })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "files" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuFiles) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuFiles })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuFiles })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuFiles })
	function command.path_(value) return made({ "--path", value.path }, { value }) end
	--: is_function(command.path_, { Place }, { OfTmsuFiles })
	function command.sort(value) return made({ "--sort", words.text(value) }, {  }) end
	--: is_function(command.sort, { String }, { OfTmsuFiles })
	function command.directory() return made({ "--directory" }, {}) end
	--: is_function(command.directory, {  }, { OfTmsuFiles })
	function command.file() return made({ "--file" }, {}) end
	--: is_function(command.file, {  }, { OfTmsuFiles })
	function command.print0() return made({ "--print0" }, {}) end
	--: is_function(command.print0, {  }, { OfTmsuFiles })
	function command.count() return made({ "--count" }, {}) end
	--: is_function(command.count, {  }, { OfTmsuFiles })
	function command.explicit() return made({ "--explicit" }, {}) end
	--: is_function(command.explicit, {  }, { OfTmsuFiles })
	function command.ignore_case() return made({ "--ignore-case" }, {}) end
	--: is_function(command.ignore_case, {  }, { OfTmsuFiles })
	M.files = command
end

--: OfTmsuImply = { is = "tmsu imply", words = List(String), places = List(Place) }
--: extends(OfTmsuImply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu imply", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuImply })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "imply" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuImply) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuImply })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuImply })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuImply })
	function command.delete() return made({ "--delete" }, {}) end
	--: is_function(command.delete, {  }, { OfTmsuImply })
	M.imply = command
end

--: OfTmsuInfo = { is = "tmsu info", words = List(String), places = List(Place) }
--: extends(OfTmsuInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu info", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuInfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "info" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuInfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuInfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuInfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuInfo })
	function command.stats() return made({ "--stats" }, {}) end
	--: is_function(command.stats, {  }, { OfTmsuInfo })
	function command.usage() return made({ "--usage" }, {}) end
	--: is_function(command.usage, {  }, { OfTmsuInfo })
	M.info = command
end

--: OfTmsuInit = { is = "tmsu init", words = List(String), places = List(Place) }
--: extends(OfTmsuInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu init", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuInit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "init" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuInit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuInit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuInit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuInit })
	M.init = command
end

--: OfTmsuMerge = { is = "tmsu merge", words = List(String), places = List(Place) }
--: extends(OfTmsuMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu merge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuMerge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "merge" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuMerge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuMerge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuMerge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuMerge })
	function command.value() return made({ "--value" }, {}) end
	--: is_function(command.value, {  }, { OfTmsuMerge })
	M.merge = command
end

--: OfTmsuMount = { is = "tmsu mount", words = List(String), places = List(Place) }
--: extends(OfTmsuMount, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu mount", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuMount })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "mount" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuMount) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuMount })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuMount })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuMount })
	function command.options() return made({ "--options" }, {}) end
	--: is_function(command.options, {  }, { OfTmsuMount })
	M.mount = command
end

--: OfTmsuRename = { is = "tmsu rename", words = List(String), places = List(Place) }
--: extends(OfTmsuRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu rename", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuRename })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "rename" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuRename) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuRename })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuRename })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuRename })
	function command.value() return made({ "--value" }, {}) end
	--: is_function(command.value, {  }, { OfTmsuRename })
	M.rename = command
end

--: OfTmsuRepair = { is = "tmsu repair", words = List(String), places = List(Place) }
--: extends(OfTmsuRepair, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu repair", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuRepair })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "repair" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuRepair) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuRepair })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuRepair })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuRepair })
	function command.path_(value) return made({ "--path", value.path }, { value }) end
	--: is_function(command.path_, { Place }, { OfTmsuRepair })
	function command.manual() return made({ "--manual" }, {}) end
	--: is_function(command.manual, {  }, { OfTmsuRepair })
	function command.pretend() return made({ "--pretend" }, {}) end
	--: is_function(command.pretend, {  }, { OfTmsuRepair })
	function command.remove() return made({ "--remove" }, {}) end
	--: is_function(command.remove, {  }, { OfTmsuRepair })
	function command.unmodified() return made({ "--unmodified" }, {}) end
	--: is_function(command.unmodified, {  }, { OfTmsuRepair })
	function command.rationalize() return made({ "--rationalize" }, {}) end
	--: is_function(command.rationalize, {  }, { OfTmsuRepair })
	M.repair = command
end

--: OfTmsuStatus = { is = "tmsu status", words = List(String), places = List(Place) }
--: extends(OfTmsuStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu status", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuStatus })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "status" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuStatus) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuStatus })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuStatus })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuStatus })
	function command.directory() return made({ "--directory" }, {}) end
	--: is_function(command.directory, {  }, { OfTmsuStatus })
	function command.no_dereference() return made({ "--no-dereference" }, {}) end
	--: is_function(command.no_dereference, {  }, { OfTmsuStatus })
	M.status = command
end

--: OfTmsuTag = { is = "tmsu tag", words = List(String), places = List(Place) }
--: extends(OfTmsuTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu tag", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuTag })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "tag" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuTag) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuTag })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuTag })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuTag })
	function command.tags(value) return made({ "--tags", words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfTmsuTag })
	function command.from(value) return made({ "--from", words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfTmsuTag })
	function command.where(value) return made({ "--where", words.text(value) }, {  }) end
	--: is_function(command.where, { String }, { OfTmsuTag })
	function command.create(value) return made({ "--create", words.text(value) }, {  }) end
	--: is_function(command.create, { String }, { OfTmsuTag })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfTmsuTag })
	function command.include_hidden() return made({ "--include-hidden" }, {}) end
	--: is_function(command.include_hidden, {  }, { OfTmsuTag })
	function command.explicit() return made({ "--explicit" }, {}) end
	--: is_function(command.explicit, {  }, { OfTmsuTag })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfTmsuTag })
	function command.no_dereference() return made({ "--no-dereference" }, {}) end
	--: is_function(command.no_dereference, {  }, { OfTmsuTag })
	M.tag = command
end

--: OfTmsuTags = { is = "tmsu tags", words = List(String), places = List(Place) }
--: extends(OfTmsuTags, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu tags", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuTags })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "tags" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuTags) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuTags })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuTags })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuTags })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfTmsuTags })
	function command.count() return made({ "--count" }, {}) end
	--: is_function(command.count, {  }, { OfTmsuTags })
	function command._1() return made({ "-1" }, {}) end
	--: is_function(command._1, {  }, { OfTmsuTags })
	function command.explicit() return made({ "--explicit" }, {}) end
	--: is_function(command.explicit, {  }, { OfTmsuTags })
	function command.no_dereference() return made({ "--no-dereference" }, {}) end
	--: is_function(command.no_dereference, {  }, { OfTmsuTags })
	function command.value() return made({ "--value" }, {}) end
	--: is_function(command.value, {  }, { OfTmsuTags })
	M.tags = command
end

--: OfTmsuUnmount = { is = "tmsu unmount", words = List(String), places = List(Place) }
--: extends(OfTmsuUnmount, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu unmount", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuUnmount })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "unmount" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuUnmount) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuUnmount })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuUnmount })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuUnmount })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfTmsuUnmount })
	function command.all_() return made({ "--all" }, {}) end
	--: is_function(command.all_, {  }, { OfTmsuUnmount })
	M.unmount = command
end

--: OfTmsuUntag = { is = "tmsu untag", words = List(String), places = List(Place) }
--: extends(OfTmsuUntag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu untag", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuUntag })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "untag" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuUntag) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuUntag })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuUntag })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuUntag })
	function command.tags(value) return made({ "--tags", words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfTmsuUntag })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfTmsuUntag })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfTmsuUntag })
	function command.no_dereference() return made({ "--no-dereference" }, {}) end
	--: is_function(command.no_dereference, {  }, { OfTmsuUntag })
	M.untag = command
end

--: OfTmsuUntagged = { is = "tmsu untagged", words = List(String), places = List(Place) }
--: extends(OfTmsuUntagged, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu untagged", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuUntagged })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "untagged" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuUntagged) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuUntagged })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuUntagged })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuUntagged })
	function command.directory() return made({ "--directory" }, {}) end
	--: is_function(command.directory, {  }, { OfTmsuUntagged })
	function command.count() return made({ "--count" }, {}) end
	--: is_function(command.count, {  }, { OfTmsuUntagged })
	function command.no_dereference() return made({ "--no-dereference" }, {}) end
	--: is_function(command.no_dereference, {  }, { OfTmsuUntagged })
	M.untagged = command
end

--: OfTmsuValues = { is = "tmsu values", words = List(String), places = List(Place) }
--: extends(OfTmsuValues, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tmsu values", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTmsuValues })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tmsu", { "values" }, list)
	 end
	--: is_function(command.call, { List(OfTmsuValues) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTmsuValues })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTmsuValues })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTmsuValues })
	function command.count() return made({ "--count" }, {}) end
	--: is_function(command.count, {  }, { OfTmsuValues })
	function command._1() return made({ "-1" }, {}) end
	--: is_function(command._1, {  }, { OfTmsuValues })
	M.values = command
end

return M
