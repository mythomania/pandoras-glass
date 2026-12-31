-- Made by lua/commands/from_manuals/write_lua.lua from 51 sources, pijul add.help to pijul unrecord.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfPijul = { is = "pijul", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijul, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijul)
		return { is = "pijul", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijul))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijul)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijul)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijul)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijul)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijul)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfPijul)
		return made({ "--version" }, {})
	end
	M.itself = command
end

--: OfPijulAdd = { is = "pijul add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulAdd)
		return { is = "pijul add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulAdd)
		return made({ "--repository", value.path }, { value })
	end
	function command.recursive()
		--: returns(OfPijulAdd)
		return made({ "--recursive" }, {})
	end
	function command.force()
		--: returns(OfPijulAdd)
		return made({ "--force" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulAdd)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulAdd)
		return made({ "--help" }, {})
	end
	M.add = command
end

--: OfPijulApply = { is = "pijul apply", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulApply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulApply)
		return { is = "pijul apply", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulApply))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "apply" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulApply)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulApply)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulApply)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulApply)
		return made({ "--repository", value.path }, { value })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfPijulApply)
		return made({ "--channel", words.checked_text(value) }, {  })
	end
	function command.deps_only()
		--: returns(OfPijulApply)
		return made({ "--deps-only" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulApply)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulApply)
		return made({ "--help" }, {})
	end
	M.apply = command
end

--: OfPijulArchive = { is = "pijul archive", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulArchive, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulArchive)
		return { is = "pijul archive", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulArchive))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "archive" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulArchive)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulArchive)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulArchive)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulArchive)
		return made({ "--repository", value.path }, { value })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfPijulArchive)
		return made({ "--channel", words.checked_text(value) }, {  })
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfPijulArchive)
		return made({ "--remote", words.checked_text(value) }, {  })
	end
	function command.k()
		--: returns(OfPijulArchive)
		return made({ "-k" }, {})
	end
	function command.state(value)
		--: is(value, String)
		--: returns(OfPijulArchive)
		return made({ "--state", words.checked_text(value) }, {  })
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfPijulArchive)
		return made({ "--change", words.checked_text(value) }, {  })
	end
	function command.prefix(value)
		--: is(value, String)
		--: returns(OfPijulArchive)
		return made({ "--prefix", words.checked_text(value) }, {  })
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfPijulArchive)
		return made({ "--umask", words.checked_text(value) }, {  })
	end
	function command.o(value)
		--: is(value, String)
		--: returns(OfPijulArchive)
		return made({ "-o", words.checked_text(value) }, {  })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulArchive)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulArchive)
		return made({ "--help" }, {})
	end
	M.archive = command
end

--: OfPijulChange = { is = "pijul change", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulChange, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulChange)
		return { is = "pijul change", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulChange))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "change" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulChange)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulChange)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulChange)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulChange)
		return made({ "--repository", value.path }, { value })
	end
	function command.context()
		--: returns(OfPijulChange)
		return made({ "--context" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulChange)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulChange)
		return made({ "--help" }, {})
	end
	M.change = command
end

--: OfPijulChannel = { is = "pijul channel", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulChannel, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulChannel)
		return { is = "pijul channel", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulChannel))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "channel" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulChannel)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulChannel)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulChannel)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulChannel)
		return made({ "--repository", value.path }, { value })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulChannel)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulChannel)
		return made({ "--help" }, {})
	end
	M.channel = command
end

--: OfPijulChannelDelete = { is = "pijul channel delete", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulChannelDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulChannelDelete)
		return { is = "pijul channel delete", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulChannelDelete))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "channel", "delete" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulChannelDelete)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulChannelDelete)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulChannelDelete)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulChannelDelete)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulChannelDelete)
		return made({ "--help" }, {})
	end
	M.channel_delete = command
end

--: OfPijulChannelNew = { is = "pijul channel new", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulChannelNew, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulChannelNew)
		return { is = "pijul channel new", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulChannelNew))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "channel", "new" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulChannelNew)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulChannelNew)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulChannelNew)
		return made({ words.checked_text(value) }, {})
	end
	function command.empty()
		--: returns(OfPijulChannelNew)
		return made({ "--empty" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulChannelNew)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulChannelNew)
		return made({ "--help" }, {})
	end
	M.channel_new = command
end

--: OfPijulChannelRename = { is = "pijul channel rename", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulChannelRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulChannelRename)
		return { is = "pijul channel rename", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulChannelRename))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "channel", "rename" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulChannelRename)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulChannelRename)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulChannelRename)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulChannelRename)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulChannelRename)
		return made({ "--help" }, {})
	end
	M.channel_rename = command
end

--: OfPijulChannelSwitch = { is = "pijul channel switch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulChannelSwitch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulChannelSwitch)
		return { is = "pijul channel switch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulChannelSwitch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "channel", "switch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulChannelSwitch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulChannelSwitch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulChannelSwitch)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulChannelSwitch)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulChannelSwitch)
		return made({ "--help" }, {})
	end
	M.channel_switch = command
end

--: OfPijulClient = { is = "pijul client", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulClient, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulClient)
		return { is = "pijul client", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulClient))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "client" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulClient)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulClient)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulClient)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulClient)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulClient)
		return made({ "--help" }, {})
	end
	M.client = command
end

--: OfPijulClone = { is = "pijul clone", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulClone)
		return { is = "pijul clone", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulClone))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "clone" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulClone)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulClone)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulClone)
		return made({ words.checked_text(value) }, {})
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfPijulClone)
		return made({ "--channel", words.checked_text(value) }, {  })
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfPijulClone)
		return made({ "--change", words.checked_text(value) }, {  })
	end
	function command.state(value)
		--: is(value, String)
		--: returns(OfPijulClone)
		return made({ "--state", words.checked_text(value) }, {  })
	end
	function command.path_(value)
		--: is(value, Place)
		--: returns(OfPijulClone)
		return made({ "--path", value.path }, { value })
	end
	function command.into(value)
		--: is(value, String)
		--: returns(OfPijulClone)
		return made({ "--into", words.checked_text(value) }, {  })
	end
	function command.k()
		--: returns(OfPijulClone)
		return made({ "-k" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulClone)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulClone)
		return made({ "--help" }, {})
	end
	M.clone = command
end

--: OfPijulCompletion = { is = "pijul completion", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulCompletion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulCompletion)
		return { is = "pijul completion", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulCompletion))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "completion" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulCompletion)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulCompletion)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulCompletion)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulCompletion)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulCompletion)
		return made({ "--help" }, {})
	end
	M.completion = command
end

--: OfPijulCompletionBash = { is = "pijul completion bash", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulCompletionBash, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulCompletionBash)
		return { is = "pijul completion bash", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulCompletionBash))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "completion", "bash" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulCompletionBash)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulCompletionBash)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulCompletionBash)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulCompletionBash)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulCompletionBash)
		return made({ "--help" }, {})
	end
	M.completion_bash = command
end

--: OfPijulCompletionElvish = { is = "pijul completion elvish", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulCompletionElvish, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulCompletionElvish)
		return { is = "pijul completion elvish", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulCompletionElvish))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "completion", "elvish" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulCompletionElvish)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulCompletionElvish)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulCompletionElvish)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulCompletionElvish)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulCompletionElvish)
		return made({ "--help" }, {})
	end
	M.completion_elvish = command
end

--: OfPijulCompletionFish = { is = "pijul completion fish", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulCompletionFish, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulCompletionFish)
		return { is = "pijul completion fish", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulCompletionFish))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "completion", "fish" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulCompletionFish)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulCompletionFish)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulCompletionFish)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulCompletionFish)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulCompletionFish)
		return made({ "--help" }, {})
	end
	M.completion_fish = command
end

--: OfPijulCompletionPowerShell = { is = "pijul completion power-shell", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulCompletionPowerShell, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulCompletionPowerShell)
		return { is = "pijul completion power-shell", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulCompletionPowerShell))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "completion", "power-shell" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulCompletionPowerShell)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulCompletionPowerShell)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulCompletionPowerShell)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulCompletionPowerShell)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulCompletionPowerShell)
		return made({ "--help" }, {})
	end
	M.completion_power_shell = command
end

--: OfPijulCompletionZsh = { is = "pijul completion zsh", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulCompletionZsh, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulCompletionZsh)
		return { is = "pijul completion zsh", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulCompletionZsh))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "completion", "zsh" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulCompletionZsh)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulCompletionZsh)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulCompletionZsh)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulCompletionZsh)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulCompletionZsh)
		return made({ "--help" }, {})
	end
	M.completion_zsh = command
end

--: OfPijulCredit = { is = "pijul credit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulCredit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulCredit)
		return { is = "pijul credit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulCredit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "credit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulCredit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulCredit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulCredit)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulCredit)
		return made({ "--repository", value.path }, { value })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfPijulCredit)
		return made({ "--channel", words.checked_text(value) }, {  })
	end
	function command.output_format(value)
		--: is(value, OneOf("plaintext", "json"))
		--: returns(OfPijulCredit)
		return made({ "--output-format", value }, {  })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulCredit)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulCredit)
		return made({ "--help" }, {})
	end
	M.credit = command
end

--: OfPijulDebug = { is = "pijul debug", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulDebug, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulDebug)
		return { is = "pijul debug", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulDebug))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "debug" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulDebug)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulDebug)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulDebug)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulDebug)
		return made({ "--repository", value.path }, { value })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfPijulDebug)
		return made({ "--channel", words.checked_text(value) }, {  })
	end
	function command.sanakirja_only()
		--: returns(OfPijulDebug)
		return made({ "--sanakirja-only" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulDebug)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulDebug)
		return made({ "--help" }, {})
	end
	M.debug = command
end

--: OfPijulDependents = { is = "pijul dependents", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulDependents, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulDependents)
		return { is = "pijul dependents", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulDependents))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "dependents" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulDependents)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulDependents)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulDependents)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulDependents)
		return made({ "--repository", value.path }, { value })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulDependents)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulDependents)
		return made({ "--help" }, {})
	end
	M.dependents = command
end

--: OfPijulDiff = { is = "pijul diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulDiff)
		return { is = "pijul diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulDiff)
		return made({ "--repository", value.path }, { value })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfPijulDiff)
		return made({ "--channel", words.checked_text(value) }, {  })
	end
	function command.output_format(value)
		--: is(value, OneOf("plaintext", "json"))
		--: returns(OfPijulDiff)
		return made({ "--output-format", value }, {  })
	end
	function command.context()
		--: returns(OfPijulDiff)
		return made({ "--context" }, {})
	end
	function command.short()
		--: returns(OfPijulDiff)
		return made({ "--short" }, {})
	end
	function command.untracked()
		--: returns(OfPijulDiff)
		return made({ "--untracked" }, {})
	end
	function command.algorithm(value)
		--: is(value, OneOf("patience", "histogram"))
		--: returns(OfPijulDiff)
		return made({ "--algorithm", value }, {  })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulDiff)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulDiff)
		return made({ "--help" }, {})
	end
	M.diff = command
end

--: OfPijulFork = { is = "pijul fork", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulFork, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulFork)
		return { is = "pijul fork", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulFork))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "fork" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulFork)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulFork)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulFork)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulFork)
		return made({ "--repository", value.path }, { value })
	end
	function command.state(value)
		--: is(value, String)
		--: returns(OfPijulFork)
		return made({ "--state", words.checked_text(value) }, {  })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfPijulFork)
		return made({ "--channel", words.checked_text(value) }, {  })
	end
	function command.change(value)
		--: is(value, String)
		--: returns(OfPijulFork)
		return made({ "--change", words.checked_text(value) }, {  })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulFork)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulFork)
		return made({ "--help" }, {})
	end
	M.fork = command
end

--: OfPijulGit = { is = "pijul git", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulGit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulGit)
		return { is = "pijul git", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulGit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "git" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulGit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulGit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulGit)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulGit)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulGit)
		return made({ "--help" }, {})
	end
	M.git = command
end

--: OfPijulHooks = { is = "pijul hooks", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulHooks, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulHooks)
		return { is = "pijul hooks", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulHooks))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "hooks" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulHooks)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulHooks)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulHooks)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulHooks)
		return made({ "--repository", value.path }, { value })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulHooks)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulHooks)
		return made({ "--help" }, {})
	end
	M.hooks = command
end

--: OfPijulHooksApprove = { is = "pijul hooks approve", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulHooksApprove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulHooksApprove)
		return { is = "pijul hooks approve", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulHooksApprove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "hooks", "approve" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulHooksApprove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulHooksApprove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulHooksApprove)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulHooksApprove)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulHooksApprove)
		return made({ "--help" }, {})
	end
	M.hooks_approve = command
end

--: OfPijulHooksRevoke = { is = "pijul hooks revoke", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulHooksRevoke, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulHooksRevoke)
		return { is = "pijul hooks revoke", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulHooksRevoke))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "hooks", "revoke" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulHooksRevoke)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulHooksRevoke)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulHooksRevoke)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulHooksRevoke)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulHooksRevoke)
		return made({ "--help" }, {})
	end
	M.hooks_revoke = command
end

--: OfPijulHooksShow = { is = "pijul hooks show", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulHooksShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulHooksShow)
		return { is = "pijul hooks show", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulHooksShow))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "hooks", "show" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulHooksShow)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulHooksShow)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulHooksShow)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulHooksShow)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulHooksShow)
		return made({ "--help" }, {})
	end
	M.hooks_show = command
end

--: OfPijulHttpToken = { is = "pijul http-token", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulHttpToken, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulHttpToken)
		return { is = "pijul http-token", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulHttpToken))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "http-token" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulHttpToken)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulHttpToken)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulHttpToken)
		return made({ words.checked_text(value) }, {})
	end
	function command.identity(value)
		--: is(value, String)
		--: returns(OfPijulHttpToken)
		return made({ "--identity", words.checked_text(value) }, {  })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulHttpToken)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulHttpToken)
		return made({ "--help" }, {})
	end
	M.http_token = command
end

--: OfPijulIdentity = { is = "pijul identity", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulIdentity, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulIdentity)
		return { is = "pijul identity", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulIdentity))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "identity" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulIdentity)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulIdentity)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulIdentity)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulIdentity)
		return made({ "--repository", value.path }, { value })
	end
	function command.no_cert_check()
		--: returns(OfPijulIdentity)
		return made({ "--no-cert-check" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulIdentity)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulIdentity)
		return made({ "--help" }, {})
	end
	M.identity = command
end

--: OfPijulIdentityEdit = { is = "pijul identity edit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulIdentityEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulIdentityEdit)
		return { is = "pijul identity edit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulIdentityEdit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "identity", "edit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulIdentityEdit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulIdentityEdit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulIdentityEdit)
		return made({ words.checked_text(value) }, {})
	end
	function command.no_link()
		--: returns(OfPijulIdentityEdit)
		return made({ "--no-link" }, {})
	end
	function command.display_name(value)
		--: is(value, String)
		--: returns(OfPijulIdentityEdit)
		return made({ "--display-name", words.checked_text(value) }, {  })
	end
	function command.email(value)
		--: is(value, String)
		--: returns(OfPijulIdentityEdit)
		return made({ "--email", words.checked_text(value) }, {  })
	end
	function command.expiry(value)
		--: is(value, String)
		--: returns(OfPijulIdentityEdit)
		return made({ "--expiry", words.checked_text(value) }, {  })
	end
	function command.new_name(value)
		--: is(value, String)
		--: returns(OfPijulIdentityEdit)
		return made({ "--new-name", words.checked_text(value) }, {  })
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfPijulIdentityEdit)
		return made({ "--remote", words.checked_text(value) }, {  })
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfPijulIdentityEdit)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulIdentityEdit)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulIdentityEdit)
		return made({ "--help" }, {})
	end
	M.identity_edit = command
end

--: OfPijulIdentityList = { is = "pijul identity list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulIdentityList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulIdentityList)
		return { is = "pijul identity list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulIdentityList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "identity", "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulIdentityList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulIdentityList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulIdentityList)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulIdentityList)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulIdentityList)
		return made({ "--help" }, {})
	end
	M.identity_list = command
end

--: OfPijulIdentityNew = { is = "pijul identity new", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulIdentityNew, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulIdentityNew)
		return { is = "pijul identity new", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulIdentityNew))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "identity", "new" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulIdentityNew)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulIdentityNew)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulIdentityNew)
		return made({ words.checked_text(value) }, {})
	end
	function command.no_link()
		--: returns(OfPijulIdentityNew)
		return made({ "--no-link" }, {})
	end
	function command.display_name(value)
		--: is(value, String)
		--: returns(OfPijulIdentityNew)
		return made({ "--display-name", words.checked_text(value) }, {  })
	end
	function command.email(value)
		--: is(value, String)
		--: returns(OfPijulIdentityNew)
		return made({ "--email", words.checked_text(value) }, {  })
	end
	function command.expiry(value)
		--: is(value, String)
		--: returns(OfPijulIdentityNew)
		return made({ "--expiry", words.checked_text(value) }, {  })
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfPijulIdentityNew)
		return made({ "--remote", words.checked_text(value) }, {  })
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfPijulIdentityNew)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulIdentityNew)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulIdentityNew)
		return made({ "--help" }, {})
	end
	M.identity_new = command
end

--: OfPijulIdentityProve = { is = "pijul identity prove", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulIdentityProve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulIdentityProve)
		return { is = "pijul identity prove", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulIdentityProve))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "identity", "prove" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulIdentityProve)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulIdentityProve)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulIdentityProve)
		return made({ words.checked_text(value) }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfPijulIdentityProve)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulIdentityProve)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulIdentityProve)
		return made({ "--help" }, {})
	end
	M.identity_prove = command
end

--: OfPijulIdentityRemove = { is = "pijul identity remove", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulIdentityRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulIdentityRemove)
		return { is = "pijul identity remove", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulIdentityRemove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "identity", "remove" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulIdentityRemove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulIdentityRemove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulIdentityRemove)
		return made({ words.checked_text(value) }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfPijulIdentityRemove)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulIdentityRemove)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulIdentityRemove)
		return made({ "--help" }, {})
	end
	M.identity_remove = command
end

--: OfPijulIdentityRepair = { is = "pijul identity repair", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulIdentityRepair, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulIdentityRepair)
		return { is = "pijul identity repair", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulIdentityRepair))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "identity", "repair" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulIdentityRepair)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulIdentityRepair)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulIdentityRepair)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulIdentityRepair)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulIdentityRepair)
		return made({ "--help" }, {})
	end
	M.identity_repair = command
end

--: OfPijulInit = { is = "pijul init", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulInit)
		return { is = "pijul init", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulInit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "init" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulInit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulInit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulInit)
		return made({ words.checked_text(value) }, {})
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfPijulInit)
		return made({ "--channel", words.checked_text(value) }, {  })
	end
	function command.kind(value)
		--: is(value, String)
		--: returns(OfPijulInit)
		return made({ "--kind", words.checked_text(value) }, {  })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulInit)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulInit)
		return made({ "--help" }, {})
	end
	M.init = command
end

--: OfPijulList = { is = "pijul list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulList)
		return { is = "pijul list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulList)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulList)
		return made({ "--repository", value.path }, { value })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulList)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulList)
		return made({ "--help" }, {})
	end
	M.list = command
end

--: OfPijulLog = { is = "pijul log", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulLog)
		return { is = "pijul log", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulLog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "log" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulLog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulLog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulLog)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulLog)
		return made({ "--repository", value.path }, { value })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfPijulLog)
		return made({ "--channel", words.checked_text(value) }, {  })
	end
	function command.hash_only()
		--: returns(OfPijulLog)
		return made({ "--hash-only" }, {})
	end
	function command.state()
		--: returns(OfPijulLog)
		return made({ "--state" }, {})
	end
	function command.description()
		--: returns(OfPijulLog)
		return made({ "--description" }, {})
	end
	function command.files()
		--: returns(OfPijulLog)
		return made({ "--files" }, {})
	end
	function command.offset(value)
		--: is(value, String)
		--: returns(OfPijulLog)
		return made({ "--offset", words.checked_text(value) }, {  })
	end
	function command.limit(value)
		--: is(value, String)
		--: returns(OfPijulLog)
		return made({ "--limit", words.checked_text(value) }, {  })
	end
	function command.output_format(value)
		--: is(value, OneOf("plaintext", "json"))
		--: returns(OfPijulLog)
		return made({ "--output-format", value }, {  })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulLog)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulLog)
		return made({ "--help" }, {})
	end
	M.log = command
end

--: OfPijulMove = { is = "pijul move", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulMove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulMove)
		return { is = "pijul move", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulMove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "move" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulMove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulMove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulMove)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulMove)
		return made({ "--repository", value.path }, { value })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulMove)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulMove)
		return made({ "--help" }, {})
	end
	M.move = command
end

--: OfPijulPull = { is = "pijul pull", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulPull)
		return { is = "pijul pull", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulPull))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "pull" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulPull)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulPull)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulPull)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulPull)
		return made({ "--repository", value.path }, { value })
	end
	function command.to_channel(value)
		--: is(value, String)
		--: returns(OfPijulPull)
		return made({ "--to-channel", words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfPijulPull)
		return made({ "--all" }, {})
	end
	function command.no_notify()
		--: returns(OfPijulPull)
		return made({ "--no-notify" }, {})
	end
	function command.json()
		--: returns(OfPijulPull)
		return made({ "--json" }, {})
	end
	function command.k()
		--: returns(OfPijulPull)
		return made({ "-k" }, {})
	end
	function command.complete()
		--: returns(OfPijulPull)
		return made({ "--complete" }, {})
	end
	function command.path_(value)
		--: is(value, Place)
		--: returns(OfPijulPull)
		return made({ "--path", value.path }, { value })
	end
	function command.from_channel(value)
		--: is(value, String)
		--: returns(OfPijulPull)
		return made({ "--from-channel", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfPijulPull)
		return made({ "--dry-run" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulPull)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulPull)
		return made({ "--help" }, {})
	end
	M.pull = command
end

--: OfPijulPush = { is = "pijul push", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulPush)
		return { is = "pijul push", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulPush))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "push" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulPush)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulPush)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulPush)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulPush)
		return made({ "--repository", value.path }, { value })
	end
	function command.from_channel(value)
		--: is(value, String)
		--: returns(OfPijulPush)
		return made({ "--from-channel", words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfPijulPush)
		return made({ "--all" }, {})
	end
	function command.k()
		--: returns(OfPijulPush)
		return made({ "-k" }, {})
	end
	function command.no_notify()
		--: returns(OfPijulPush)
		return made({ "--no-notify" }, {})
	end
	function command.path_(value)
		--: is(value, Place)
		--: returns(OfPijulPush)
		return made({ "--path", value.path }, { value })
	end
	function command.to_channel(value)
		--: is(value, String)
		--: returns(OfPijulPush)
		return made({ "--to-channel", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfPijulPush)
		return made({ "--dry-run" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulPush)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulPush)
		return made({ "--help" }, {})
	end
	M.push = command
end

--: OfPijulRecord = { is = "pijul record", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulRecord, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulRecord)
		return { is = "pijul record", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulRecord))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "record" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulRecord)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulRecord)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulRecord)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulRecord)
		return made({ "--repository", value.path }, { value })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfPijulRecord)
		return made({ "--channel", words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfPijulRecord)
		return made({ "--all" }, {})
	end
	function command.split_per_root()
		--: returns(OfPijulRecord)
		return made({ "--split-per-root" }, {})
	end
	function command.force()
		--: returns(OfPijulRecord)
		return made({ "--force" }, {})
	end
	function command.accept_conflict_markers()
		--: returns(OfPijulRecord)
		return made({ "--accept-conflict-markers" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfPijulRecord)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.description(value)
		--: is(value, String)
		--: returns(OfPijulRecord)
		return made({ "--description", words.checked_text(value) }, {  })
	end
	function command.author(value)
		--: is(value, String)
		--: returns(OfPijulRecord)
		return made({ "--author", words.checked_text(value) }, {  })
	end
	function command.timestamp(value)
		--: is(value, String)
		--: returns(OfPijulRecord)
		return made({ "--timestamp", words.checked_text(value) }, {  })
	end
	function command.identity(value)
		--: is(value, String)
		--: returns(OfPijulRecord)
		return made({ "--identity", words.checked_text(value) }, {  })
	end
	function command.amend(value)
		--: is(value, Optional(String))
		--: returns(OfPijulRecord)
		if value then return made({ "--amend", words.checked_text(value) }, {  }) end return made({ "--amend" }, {})
	end
	function command.algorithm(value)
		--: is(value, OneOf("patience", "histogram"))
		--: returns(OfPijulRecord)
		return made({ "--algorithm", value }, {  })
	end
	function command.from_change(value)
		--: is(value, Place)
		--: returns(OfPijulRecord)
		return made({ "--from-change", value.path }, { value })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulRecord)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulRecord)
		return made({ "--help" }, {})
	end
	M.record = command
end

--: OfPijulRemote = { is = "pijul remote", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulRemote, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulRemote)
		return { is = "pijul remote", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulRemote))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "remote" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulRemote)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulRemote)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulRemote)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulRemote)
		return made({ "--repository", value.path }, { value })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulRemote)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulRemote)
		return made({ "--help" }, {})
	end
	M.remote = command
end

--: OfPijulRemoteDefault = { is = "pijul remote default", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulRemoteDefault, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulRemoteDefault)
		return { is = "pijul remote default", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulRemoteDefault))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "remote", "default" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulRemoteDefault)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulRemoteDefault)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulRemoteDefault)
		return made({ words.checked_text(value) }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulRemoteDefault)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulRemoteDefault)
		return made({ "--help" }, {})
	end
	M.remote_default = command
end

--: OfPijulRemoteDelete = { is = "pijul remote delete", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulRemoteDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulRemoteDelete)
		return { is = "pijul remote delete", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulRemoteDelete))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "remote", "delete" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulRemoteDelete)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulRemoteDelete)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulRemoteDelete)
		return made({ words.checked_text(value) }, {})
	end
	function command.exact()
		--: returns(OfPijulRemoteDelete)
		return made({ "--exact" }, {})
	end
	function command.flood()
		--: returns(OfPijulRemoteDelete)
		return made({ "--flood" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulRemoteDelete)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulRemoteDelete)
		return made({ "--help" }, {})
	end
	M.remote_delete = command
end

--: OfPijulRemove = { is = "pijul remove", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulRemove)
		return { is = "pijul remove", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulRemove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "remove" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulRemove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulRemove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulRemove)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulRemove)
		return made({ "--repository", value.path }, { value })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulRemove)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulRemove)
		return made({ "--help" }, {})
	end
	M.remove = command
end

--: OfPijulReset = { is = "pijul reset", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulReset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulReset)
		return { is = "pijul reset", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulReset))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "reset" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulReset)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulReset)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulReset)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulReset)
		return made({ "--repository", value.path }, { value })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfPijulReset)
		return made({ "--channel", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfPijulReset)
		return made({ "--dry-run" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulReset)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulReset)
		return made({ "--help" }, {})
	end
	M.reset = command
end

--: OfPijulSquash = { is = "pijul squash", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulSquash, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulSquash)
		return { is = "pijul squash", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulSquash))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "squash" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulSquash)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulSquash)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulSquash)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulSquash)
		return made({ "--repository", value.path }, { value })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfPijulSquash)
		return made({ "--channel", words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfPijulSquash)
		return made({ "--force" }, {})
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfPijulSquash)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.description(value)
		--: is(value, String)
		--: returns(OfPijulSquash)
		return made({ "--description", words.checked_text(value) }, {  })
	end
	function command.author(value)
		--: is(value, String)
		--: returns(OfPijulSquash)
		return made({ "--author", words.checked_text(value) }, {  })
	end
	function command.timestamp(value)
		--: is(value, String)
		--: returns(OfPijulSquash)
		return made({ "--timestamp", words.checked_text(value) }, {  })
	end
	function command.identity(value)
		--: is(value, String)
		--: returns(OfPijulSquash)
		return made({ "--identity", words.checked_text(value) }, {  })
	end
	function command.remote(value)
		--: is(value, Optional(String))
		--: returns(OfPijulSquash)
		if value then return made({ "--remote", words.checked_text(value) }, {  }) end return made({ "--remote" }, {})
	end
	function command.remote_channel(value)
		--: is(value, String)
		--: returns(OfPijulSquash)
		return made({ "--remote-channel", words.checked_text(value) }, {  })
	end
	function command.k()
		--: returns(OfPijulSquash)
		return made({ "-k" }, {})
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulSquash)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulSquash)
		return made({ "--help" }, {})
	end
	M.squash = command
end

--: OfPijulStatus = { is = "pijul status", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulStatus)
		return { is = "pijul status", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulStatus))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "status" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulStatus)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulStatus)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulStatus)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulStatus)
		return made({ "--repository", value.path }, { value })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfPijulStatus)
		return made({ "--channel", words.checked_text(value) }, {  })
	end
	function command.output_format(value)
		--: is(value, OneOf("plaintext", "json"))
		--: returns(OfPijulStatus)
		return made({ "--output-format", value }, {  })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulStatus)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulStatus)
		return made({ "--help" }, {})
	end
	M.status = command
end

--: OfPijulUnrecord = { is = "pijul unrecord", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPijulUnrecord, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPijulUnrecord)
		return { is = "pijul unrecord", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPijulUnrecord))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pijul", { "unrecord" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPijulUnrecord)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPijulUnrecord)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPijulUnrecord)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, Place)
		--: returns(OfPijulUnrecord)
		return made({ "--repository", value.path }, { value })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfPijulUnrecord)
		return made({ "--channel", words.checked_text(value) }, {  })
	end
	function command.reset()
		--: returns(OfPijulUnrecord)
		return made({ "--reset" }, {})
	end
	function command.show_changes(value)
		--: is(value, Number)
		--: returns(OfPijulUnrecord)
		return made({ "--show-changes", words.text_from_number(value) }, {  })
	end
	function command.config(value)
		--: is(value, String)
		--: returns(OfPijulUnrecord)
		return made({ "--config", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfPijulUnrecord)
		return made({ "--help" }, {})
	end
	M.unrecord = command
end

return M
