-- Made by lua/commands/from_manuals/typed.lua from 51 sources, pijul add.help to pijul unrecord.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfPijul = { is = "pijul", words = List(String), places = List(Place) }
--: extends(OfPijul, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijul })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", {  }, list)
	 end
	--: is_function(command.call, { List(OfPijul) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijul })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijul })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijul })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijul })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijul })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfPijul })
	M.itself = command
end

--: OfPijulAdd = { is = "pijul add", words = List(String), places = List(Place) }
--: extends(OfPijulAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "add" }, list)
	 end
	--: is_function(command.call, { List(OfPijulAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulAdd })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulAdd })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfPijulAdd })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfPijulAdd })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulAdd })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulAdd })
	M.add = command
end

--: OfPijulApply = { is = "pijul apply", words = List(String), places = List(Place) }
--: extends(OfPijulApply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul apply", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulApply })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "apply" }, list)
	 end
	--: is_function(command.call, { List(OfPijulApply) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulApply })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulApply })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulApply })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulApply })
	function command.channel(value) return made({ "--channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfPijulApply })
	function command.deps_only() return made({ "--deps-only" }, {}) end
	--: is_function(command.deps_only, {  }, { OfPijulApply })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulApply })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulApply })
	M.apply = command
end

--: OfPijulArchive = { is = "pijul archive", words = List(String), places = List(Place) }
--: extends(OfPijulArchive, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul archive", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulArchive })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "archive" }, list)
	 end
	--: is_function(command.call, { List(OfPijulArchive) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulArchive })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulArchive })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulArchive })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulArchive })
	function command.channel(value) return made({ "--channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfPijulArchive })
	function command.remote(value) return made({ "--remote", words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfPijulArchive })
	function command.k() return made({ "-k" }, {}) end
	--: is_function(command.k, {  }, { OfPijulArchive })
	function command.state(value) return made({ "--state", words.text(value) }, {  }) end
	--: is_function(command.state, { String }, { OfPijulArchive })
	function command.change(value) return made({ "--change", words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfPijulArchive })
	function command.prefix(value) return made({ "--prefix", words.text(value) }, {  }) end
	--: is_function(command.prefix, { String }, { OfPijulArchive })
	function command.umask(value) return made({ "--umask", words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfPijulArchive })
	function command.o(value) return made({ "-o", words.text(value) }, {  }) end
	--: is_function(command.o, { String }, { OfPijulArchive })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulArchive })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulArchive })
	M.archive = command
end

--: OfPijulChange = { is = "pijul change", words = List(String), places = List(Place) }
--: extends(OfPijulChange, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul change", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulChange })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "change" }, list)
	 end
	--: is_function(command.call, { List(OfPijulChange) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulChange })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulChange })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulChange })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulChange })
	function command.context() return made({ "--context" }, {}) end
	--: is_function(command.context, {  }, { OfPijulChange })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulChange })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulChange })
	M.change = command
end

--: OfPijulChannel = { is = "pijul channel", words = List(String), places = List(Place) }
--: extends(OfPijulChannel, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul channel", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulChannel })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "channel" }, list)
	 end
	--: is_function(command.call, { List(OfPijulChannel) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulChannel })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulChannel })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulChannel })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulChannel })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulChannel })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulChannel })
	M.channel = command
end

--: OfPijulChannelDelete = { is = "pijul channel delete", words = List(String), places = List(Place) }
--: extends(OfPijulChannelDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul channel delete", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulChannelDelete })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "channel", "delete" }, list)
	 end
	--: is_function(command.call, { List(OfPijulChannelDelete) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulChannelDelete })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulChannelDelete })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulChannelDelete })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulChannelDelete })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulChannelDelete })
	M.channel_delete = command
end

--: OfPijulChannelNew = { is = "pijul channel new", words = List(String), places = List(Place) }
--: extends(OfPijulChannelNew, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul channel new", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulChannelNew })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "channel", "new" }, list)
	 end
	--: is_function(command.call, { List(OfPijulChannelNew) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulChannelNew })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulChannelNew })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulChannelNew })
	function command.empty() return made({ "--empty" }, {}) end
	--: is_function(command.empty, {  }, { OfPijulChannelNew })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulChannelNew })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulChannelNew })
	M.channel_new = command
end

--: OfPijulChannelRename = { is = "pijul channel rename", words = List(String), places = List(Place) }
--: extends(OfPijulChannelRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul channel rename", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulChannelRename })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "channel", "rename" }, list)
	 end
	--: is_function(command.call, { List(OfPijulChannelRename) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulChannelRename })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulChannelRename })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulChannelRename })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulChannelRename })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulChannelRename })
	M.channel_rename = command
end

--: OfPijulChannelSwitch = { is = "pijul channel switch", words = List(String), places = List(Place) }
--: extends(OfPijulChannelSwitch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul channel switch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulChannelSwitch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "channel", "switch" }, list)
	 end
	--: is_function(command.call, { List(OfPijulChannelSwitch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulChannelSwitch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulChannelSwitch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulChannelSwitch })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulChannelSwitch })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulChannelSwitch })
	M.channel_switch = command
end

--: OfPijulClient = { is = "pijul client", words = List(String), places = List(Place) }
--: extends(OfPijulClient, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul client", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulClient })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "client" }, list)
	 end
	--: is_function(command.call, { List(OfPijulClient) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulClient })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulClient })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulClient })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulClient })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulClient })
	M.client = command
end

--: OfPijulClone = { is = "pijul clone", words = List(String), places = List(Place) }
--: extends(OfPijulClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul clone", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulClone })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "clone" }, list)
	 end
	--: is_function(command.call, { List(OfPijulClone) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulClone })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulClone })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulClone })
	function command.channel(value) return made({ "--channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfPijulClone })
	function command.change(value) return made({ "--change", words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfPijulClone })
	function command.state(value) return made({ "--state", words.text(value) }, {  }) end
	--: is_function(command.state, { String }, { OfPijulClone })
	function command.path_(value) return made({ "--path", value.path }, { value }) end
	--: is_function(command.path_, { Place }, { OfPijulClone })
	function command.into(value) return made({ "--into", words.text(value) }, {  }) end
	--: is_function(command.into, { String }, { OfPijulClone })
	function command.k() return made({ "-k" }, {}) end
	--: is_function(command.k, {  }, { OfPijulClone })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulClone })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulClone })
	M.clone = command
end

--: OfPijulCompletion = { is = "pijul completion", words = List(String), places = List(Place) }
--: extends(OfPijulCompletion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul completion", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulCompletion })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "completion" }, list)
	 end
	--: is_function(command.call, { List(OfPijulCompletion) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulCompletion })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulCompletion })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulCompletion })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulCompletion })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulCompletion })
	M.completion = command
end

--: OfPijulCompletionBash = { is = "pijul completion bash", words = List(String), places = List(Place) }
--: extends(OfPijulCompletionBash, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul completion bash", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulCompletionBash })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "completion", "bash" }, list)
	 end
	--: is_function(command.call, { List(OfPijulCompletionBash) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulCompletionBash })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulCompletionBash })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulCompletionBash })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulCompletionBash })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulCompletionBash })
	M.completion_bash = command
end

--: OfPijulCompletionElvish = { is = "pijul completion elvish", words = List(String), places = List(Place) }
--: extends(OfPijulCompletionElvish, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul completion elvish", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulCompletionElvish })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "completion", "elvish" }, list)
	 end
	--: is_function(command.call, { List(OfPijulCompletionElvish) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulCompletionElvish })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulCompletionElvish })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulCompletionElvish })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulCompletionElvish })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulCompletionElvish })
	M.completion_elvish = command
end

--: OfPijulCompletionFish = { is = "pijul completion fish", words = List(String), places = List(Place) }
--: extends(OfPijulCompletionFish, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul completion fish", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulCompletionFish })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "completion", "fish" }, list)
	 end
	--: is_function(command.call, { List(OfPijulCompletionFish) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulCompletionFish })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulCompletionFish })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulCompletionFish })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulCompletionFish })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulCompletionFish })
	M.completion_fish = command
end

--: OfPijulCompletionPowerShell = { is = "pijul completion power-shell", words = List(String), places = List(Place) }
--: extends(OfPijulCompletionPowerShell, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul completion power-shell", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulCompletionPowerShell })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "completion", "power-shell" }, list)
	 end
	--: is_function(command.call, { List(OfPijulCompletionPowerShell) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulCompletionPowerShell })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulCompletionPowerShell })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulCompletionPowerShell })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulCompletionPowerShell })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulCompletionPowerShell })
	M.completion_power_shell = command
end

--: OfPijulCompletionZsh = { is = "pijul completion zsh", words = List(String), places = List(Place) }
--: extends(OfPijulCompletionZsh, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul completion zsh", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulCompletionZsh })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "completion", "zsh" }, list)
	 end
	--: is_function(command.call, { List(OfPijulCompletionZsh) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulCompletionZsh })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulCompletionZsh })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulCompletionZsh })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulCompletionZsh })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulCompletionZsh })
	M.completion_zsh = command
end

--: OfPijulCredit = { is = "pijul credit", words = List(String), places = List(Place) }
--: extends(OfPijulCredit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul credit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulCredit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "credit" }, list)
	 end
	--: is_function(command.call, { List(OfPijulCredit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulCredit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulCredit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulCredit })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulCredit })
	function command.channel(value) return made({ "--channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfPijulCredit })
	function command.output_format(value) return made({ "--output-format", value }, {  }) end
	--: is_function(command.output_format, { OneOf("plaintext", "json") }, { OfPijulCredit })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulCredit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulCredit })
	M.credit = command
end

--: OfPijulDebug = { is = "pijul debug", words = List(String), places = List(Place) }
--: extends(OfPijulDebug, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul debug", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulDebug })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "debug" }, list)
	 end
	--: is_function(command.call, { List(OfPijulDebug) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulDebug })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulDebug })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulDebug })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulDebug })
	function command.channel(value) return made({ "--channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfPijulDebug })
	function command.sanakirja_only() return made({ "--sanakirja-only" }, {}) end
	--: is_function(command.sanakirja_only, {  }, { OfPijulDebug })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulDebug })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulDebug })
	M.debug = command
end

--: OfPijulDependents = { is = "pijul dependents", words = List(String), places = List(Place) }
--: extends(OfPijulDependents, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul dependents", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulDependents })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "dependents" }, list)
	 end
	--: is_function(command.call, { List(OfPijulDependents) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulDependents })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulDependents })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulDependents })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulDependents })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulDependents })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulDependents })
	M.dependents = command
end

--: OfPijulDiff = { is = "pijul diff", words = List(String), places = List(Place) }
--: extends(OfPijulDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "diff" }, list)
	 end
	--: is_function(command.call, { List(OfPijulDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulDiff })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulDiff })
	function command.channel(value) return made({ "--channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfPijulDiff })
	function command.output_format(value) return made({ "--output-format", value }, {  }) end
	--: is_function(command.output_format, { OneOf("plaintext", "json") }, { OfPijulDiff })
	function command.context() return made({ "--context" }, {}) end
	--: is_function(command.context, {  }, { OfPijulDiff })
	function command.short() return made({ "--short" }, {}) end
	--: is_function(command.short, {  }, { OfPijulDiff })
	function command.untracked() return made({ "--untracked" }, {}) end
	--: is_function(command.untracked, {  }, { OfPijulDiff })
	function command.algorithm(value) return made({ "--algorithm", value }, {  }) end
	--: is_function(command.algorithm, { OneOf("patience", "histogram") }, { OfPijulDiff })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulDiff })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulDiff })
	M.diff = command
end

--: OfPijulFork = { is = "pijul fork", words = List(String), places = List(Place) }
--: extends(OfPijulFork, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul fork", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulFork })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "fork" }, list)
	 end
	--: is_function(command.call, { List(OfPijulFork) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulFork })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulFork })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulFork })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulFork })
	function command.state(value) return made({ "--state", words.text(value) }, {  }) end
	--: is_function(command.state, { String }, { OfPijulFork })
	function command.channel(value) return made({ "--channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfPijulFork })
	function command.change(value) return made({ "--change", words.text(value) }, {  }) end
	--: is_function(command.change, { String }, { OfPijulFork })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulFork })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulFork })
	M.fork = command
end

--: OfPijulGit = { is = "pijul git", words = List(String), places = List(Place) }
--: extends(OfPijulGit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul git", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulGit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "git" }, list)
	 end
	--: is_function(command.call, { List(OfPijulGit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulGit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulGit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulGit })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulGit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulGit })
	M.git = command
end

--: OfPijulHooks = { is = "pijul hooks", words = List(String), places = List(Place) }
--: extends(OfPijulHooks, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul hooks", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulHooks })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "hooks" }, list)
	 end
	--: is_function(command.call, { List(OfPijulHooks) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulHooks })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulHooks })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulHooks })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulHooks })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulHooks })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulHooks })
	M.hooks = command
end

--: OfPijulHooksApprove = { is = "pijul hooks approve", words = List(String), places = List(Place) }
--: extends(OfPijulHooksApprove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul hooks approve", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulHooksApprove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "hooks", "approve" }, list)
	 end
	--: is_function(command.call, { List(OfPijulHooksApprove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulHooksApprove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulHooksApprove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulHooksApprove })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulHooksApprove })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulHooksApprove })
	M.hooks_approve = command
end

--: OfPijulHooksRevoke = { is = "pijul hooks revoke", words = List(String), places = List(Place) }
--: extends(OfPijulHooksRevoke, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul hooks revoke", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulHooksRevoke })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "hooks", "revoke" }, list)
	 end
	--: is_function(command.call, { List(OfPijulHooksRevoke) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulHooksRevoke })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulHooksRevoke })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulHooksRevoke })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulHooksRevoke })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulHooksRevoke })
	M.hooks_revoke = command
end

--: OfPijulHooksShow = { is = "pijul hooks show", words = List(String), places = List(Place) }
--: extends(OfPijulHooksShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul hooks show", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulHooksShow })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "hooks", "show" }, list)
	 end
	--: is_function(command.call, { List(OfPijulHooksShow) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulHooksShow })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulHooksShow })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulHooksShow })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulHooksShow })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulHooksShow })
	M.hooks_show = command
end

--: OfPijulHttpToken = { is = "pijul http-token", words = List(String), places = List(Place) }
--: extends(OfPijulHttpToken, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul http-token", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulHttpToken })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "http-token" }, list)
	 end
	--: is_function(command.call, { List(OfPijulHttpToken) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulHttpToken })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulHttpToken })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulHttpToken })
	function command.identity(value) return made({ "--identity", words.text(value) }, {  }) end
	--: is_function(command.identity, { String }, { OfPijulHttpToken })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulHttpToken })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulHttpToken })
	M.http_token = command
end

--: OfPijulIdentity = { is = "pijul identity", words = List(String), places = List(Place) }
--: extends(OfPijulIdentity, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul identity", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulIdentity })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "identity" }, list)
	 end
	--: is_function(command.call, { List(OfPijulIdentity) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulIdentity })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulIdentity })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulIdentity })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulIdentity })
	function command.no_cert_check() return made({ "--no-cert-check" }, {}) end
	--: is_function(command.no_cert_check, {  }, { OfPijulIdentity })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulIdentity })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulIdentity })
	M.identity = command
end

--: OfPijulIdentityEdit = { is = "pijul identity edit", words = List(String), places = List(Place) }
--: extends(OfPijulIdentityEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul identity edit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulIdentityEdit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "identity", "edit" }, list)
	 end
	--: is_function(command.call, { List(OfPijulIdentityEdit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulIdentityEdit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulIdentityEdit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulIdentityEdit })
	function command.no_link() return made({ "--no-link" }, {}) end
	--: is_function(command.no_link, {  }, { OfPijulIdentityEdit })
	function command.display_name(value) return made({ "--display-name", words.text(value) }, {  }) end
	--: is_function(command.display_name, { String }, { OfPijulIdentityEdit })
	function command.email(value) return made({ "--email", words.text(value) }, {  }) end
	--: is_function(command.email, { String }, { OfPijulIdentityEdit })
	function command.expiry(value) return made({ "--expiry", words.text(value) }, {  }) end
	--: is_function(command.expiry, { String }, { OfPijulIdentityEdit })
	function command.new_name(value) return made({ "--new-name", words.text(value) }, {  }) end
	--: is_function(command.new_name, { String }, { OfPijulIdentityEdit })
	function command.remote(value) return made({ "--remote", words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfPijulIdentityEdit })
	function command.username(value) return made({ "--username", words.text(value) }, {  }) end
	--: is_function(command.username, { String }, { OfPijulIdentityEdit })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulIdentityEdit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulIdentityEdit })
	M.identity_edit = command
end

--: OfPijulIdentityList = { is = "pijul identity list", words = List(String), places = List(Place) }
--: extends(OfPijulIdentityList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul identity list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulIdentityList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "identity", "list" }, list)
	 end
	--: is_function(command.call, { List(OfPijulIdentityList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulIdentityList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulIdentityList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulIdentityList })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulIdentityList })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulIdentityList })
	M.identity_list = command
end

--: OfPijulIdentityNew = { is = "pijul identity new", words = List(String), places = List(Place) }
--: extends(OfPijulIdentityNew, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul identity new", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulIdentityNew })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "identity", "new" }, list)
	 end
	--: is_function(command.call, { List(OfPijulIdentityNew) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulIdentityNew })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulIdentityNew })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulIdentityNew })
	function command.no_link() return made({ "--no-link" }, {}) end
	--: is_function(command.no_link, {  }, { OfPijulIdentityNew })
	function command.display_name(value) return made({ "--display-name", words.text(value) }, {  }) end
	--: is_function(command.display_name, { String }, { OfPijulIdentityNew })
	function command.email(value) return made({ "--email", words.text(value) }, {  }) end
	--: is_function(command.email, { String }, { OfPijulIdentityNew })
	function command.expiry(value) return made({ "--expiry", words.text(value) }, {  }) end
	--: is_function(command.expiry, { String }, { OfPijulIdentityNew })
	function command.remote(value) return made({ "--remote", words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfPijulIdentityNew })
	function command.username(value) return made({ "--username", words.text(value) }, {  }) end
	--: is_function(command.username, { String }, { OfPijulIdentityNew })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulIdentityNew })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulIdentityNew })
	M.identity_new = command
end

--: OfPijulIdentityProve = { is = "pijul identity prove", words = List(String), places = List(Place) }
--: extends(OfPijulIdentityProve, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul identity prove", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulIdentityProve })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "identity", "prove" }, list)
	 end
	--: is_function(command.call, { List(OfPijulIdentityProve) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulIdentityProve })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulIdentityProve })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulIdentityProve })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfPijulIdentityProve })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulIdentityProve })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulIdentityProve })
	M.identity_prove = command
end

--: OfPijulIdentityRemove = { is = "pijul identity remove", words = List(String), places = List(Place) }
--: extends(OfPijulIdentityRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul identity remove", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulIdentityRemove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "identity", "remove" }, list)
	 end
	--: is_function(command.call, { List(OfPijulIdentityRemove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulIdentityRemove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulIdentityRemove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulIdentityRemove })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfPijulIdentityRemove })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulIdentityRemove })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulIdentityRemove })
	M.identity_remove = command
end

--: OfPijulIdentityRepair = { is = "pijul identity repair", words = List(String), places = List(Place) }
--: extends(OfPijulIdentityRepair, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul identity repair", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulIdentityRepair })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "identity", "repair" }, list)
	 end
	--: is_function(command.call, { List(OfPijulIdentityRepair) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulIdentityRepair })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulIdentityRepair })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulIdentityRepair })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulIdentityRepair })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulIdentityRepair })
	M.identity_repair = command
end

--: OfPijulInit = { is = "pijul init", words = List(String), places = List(Place) }
--: extends(OfPijulInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul init", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulInit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "init" }, list)
	 end
	--: is_function(command.call, { List(OfPijulInit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulInit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulInit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulInit })
	function command.channel(value) return made({ "--channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfPijulInit })
	function command.kind(value) return made({ "--kind", words.text(value) }, {  }) end
	--: is_function(command.kind, { String }, { OfPijulInit })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulInit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulInit })
	M.init = command
end

--: OfPijulList = { is = "pijul list", words = List(String), places = List(Place) }
--: extends(OfPijulList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "list" }, list)
	 end
	--: is_function(command.call, { List(OfPijulList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulList })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulList })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulList })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulList })
	M.list = command
end

--: OfPijulLog = { is = "pijul log", words = List(String), places = List(Place) }
--: extends(OfPijulLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul log", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulLog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "log" }, list)
	 end
	--: is_function(command.call, { List(OfPijulLog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulLog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulLog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulLog })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulLog })
	function command.channel(value) return made({ "--channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfPijulLog })
	function command.hash_only() return made({ "--hash-only" }, {}) end
	--: is_function(command.hash_only, {  }, { OfPijulLog })
	function command.state() return made({ "--state" }, {}) end
	--: is_function(command.state, {  }, { OfPijulLog })
	function command.description() return made({ "--description" }, {}) end
	--: is_function(command.description, {  }, { OfPijulLog })
	function command.files() return made({ "--files" }, {}) end
	--: is_function(command.files, {  }, { OfPijulLog })
	function command.offset(value) return made({ "--offset", words.text(value) }, {  }) end
	--: is_function(command.offset, { String }, { OfPijulLog })
	function command.limit(value) return made({ "--limit", words.text(value) }, {  }) end
	--: is_function(command.limit, { String }, { OfPijulLog })
	function command.output_format(value) return made({ "--output-format", value }, {  }) end
	--: is_function(command.output_format, { OneOf("plaintext", "json") }, { OfPijulLog })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulLog })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulLog })
	M.log = command
end

--: OfPijulMove = { is = "pijul move", words = List(String), places = List(Place) }
--: extends(OfPijulMove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul move", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulMove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "move" }, list)
	 end
	--: is_function(command.call, { List(OfPijulMove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulMove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulMove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulMove })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulMove })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulMove })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulMove })
	M.move = command
end

--: OfPijulPull = { is = "pijul pull", words = List(String), places = List(Place) }
--: extends(OfPijulPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul pull", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulPull })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "pull" }, list)
	 end
	--: is_function(command.call, { List(OfPijulPull) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulPull })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulPull })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulPull })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulPull })
	function command.to_channel(value) return made({ "--to-channel", words.text(value) }, {  }) end
	--: is_function(command.to_channel, { String }, { OfPijulPull })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfPijulPull })
	function command.no_notify() return made({ "--no-notify" }, {}) end
	--: is_function(command.no_notify, {  }, { OfPijulPull })
	function command.json() return made({ "--json" }, {}) end
	--: is_function(command.json, {  }, { OfPijulPull })
	function command.k() return made({ "-k" }, {}) end
	--: is_function(command.k, {  }, { OfPijulPull })
	function command.complete() return made({ "--complete" }, {}) end
	--: is_function(command.complete, {  }, { OfPijulPull })
	function command.path_(value) return made({ "--path", value.path }, { value }) end
	--: is_function(command.path_, { Place }, { OfPijulPull })
	function command.from_channel(value) return made({ "--from-channel", words.text(value) }, {  }) end
	--: is_function(command.from_channel, { String }, { OfPijulPull })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfPijulPull })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulPull })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulPull })
	M.pull = command
end

--: OfPijulPush = { is = "pijul push", words = List(String), places = List(Place) }
--: extends(OfPijulPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul push", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulPush })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "push" }, list)
	 end
	--: is_function(command.call, { List(OfPijulPush) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulPush })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulPush })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulPush })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulPush })
	function command.from_channel(value) return made({ "--from-channel", words.text(value) }, {  }) end
	--: is_function(command.from_channel, { String }, { OfPijulPush })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfPijulPush })
	function command.k() return made({ "-k" }, {}) end
	--: is_function(command.k, {  }, { OfPijulPush })
	function command.no_notify() return made({ "--no-notify" }, {}) end
	--: is_function(command.no_notify, {  }, { OfPijulPush })
	function command.path_(value) return made({ "--path", value.path }, { value }) end
	--: is_function(command.path_, { Place }, { OfPijulPush })
	function command.to_channel(value) return made({ "--to-channel", words.text(value) }, {  }) end
	--: is_function(command.to_channel, { String }, { OfPijulPush })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfPijulPush })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulPush })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulPush })
	M.push = command
end

--: OfPijulRecord = { is = "pijul record", words = List(String), places = List(Place) }
--: extends(OfPijulRecord, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul record", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulRecord })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "record" }, list)
	 end
	--: is_function(command.call, { List(OfPijulRecord) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulRecord })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulRecord })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulRecord })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulRecord })
	function command.channel(value) return made({ "--channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfPijulRecord })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfPijulRecord })
	function command.split_per_root() return made({ "--split-per-root" }, {}) end
	--: is_function(command.split_per_root, {  }, { OfPijulRecord })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfPijulRecord })
	function command.accept_conflict_markers() return made({ "--accept-conflict-markers" }, {}) end
	--: is_function(command.accept_conflict_markers, {  }, { OfPijulRecord })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfPijulRecord })
	function command.description(value) return made({ "--description", words.text(value) }, {  }) end
	--: is_function(command.description, { String }, { OfPijulRecord })
	function command.author(value) return made({ "--author", words.text(value) }, {  }) end
	--: is_function(command.author, { String }, { OfPijulRecord })
	function command.timestamp(value) return made({ "--timestamp", words.text(value) }, {  }) end
	--: is_function(command.timestamp, { String }, { OfPijulRecord })
	function command.identity(value) return made({ "--identity", words.text(value) }, {  }) end
	--: is_function(command.identity, { String }, { OfPijulRecord })
	function command.amend(value) if value then return made({ "--amend", words.text(value) }, {  }) end return made({ "--amend" }, {}) end
	--: is_function(command.amend, { Optional(String) }, { OfPijulRecord })
	function command.algorithm(value) return made({ "--algorithm", value }, {  }) end
	--: is_function(command.algorithm, { OneOf("patience", "histogram") }, { OfPijulRecord })
	function command.from_change(value) return made({ "--from-change", value.path }, { value }) end
	--: is_function(command.from_change, { Place }, { OfPijulRecord })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulRecord })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulRecord })
	M.record = command
end

--: OfPijulRemote = { is = "pijul remote", words = List(String), places = List(Place) }
--: extends(OfPijulRemote, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul remote", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulRemote })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "remote" }, list)
	 end
	--: is_function(command.call, { List(OfPijulRemote) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulRemote })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulRemote })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulRemote })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulRemote })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulRemote })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulRemote })
	M.remote = command
end

--: OfPijulRemoteDefault = { is = "pijul remote default", words = List(String), places = List(Place) }
--: extends(OfPijulRemoteDefault, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul remote default", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulRemoteDefault })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "remote", "default" }, list)
	 end
	--: is_function(command.call, { List(OfPijulRemoteDefault) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulRemoteDefault })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulRemoteDefault })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulRemoteDefault })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulRemoteDefault })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulRemoteDefault })
	M.remote_default = command
end

--: OfPijulRemoteDelete = { is = "pijul remote delete", words = List(String), places = List(Place) }
--: extends(OfPijulRemoteDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul remote delete", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulRemoteDelete })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "remote", "delete" }, list)
	 end
	--: is_function(command.call, { List(OfPijulRemoteDelete) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulRemoteDelete })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulRemoteDelete })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulRemoteDelete })
	function command.exact() return made({ "--exact" }, {}) end
	--: is_function(command.exact, {  }, { OfPijulRemoteDelete })
	function command.flood() return made({ "--flood" }, {}) end
	--: is_function(command.flood, {  }, { OfPijulRemoteDelete })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulRemoteDelete })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulRemoteDelete })
	M.remote_delete = command
end

--: OfPijulRemove = { is = "pijul remove", words = List(String), places = List(Place) }
--: extends(OfPijulRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul remove", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulRemove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "remove" }, list)
	 end
	--: is_function(command.call, { List(OfPijulRemove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulRemove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulRemove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulRemove })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulRemove })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulRemove })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulRemove })
	M.remove = command
end

--: OfPijulReset = { is = "pijul reset", words = List(String), places = List(Place) }
--: extends(OfPijulReset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul reset", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulReset })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "reset" }, list)
	 end
	--: is_function(command.call, { List(OfPijulReset) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulReset })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulReset })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulReset })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulReset })
	function command.channel(value) return made({ "--channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfPijulReset })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfPijulReset })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulReset })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulReset })
	M.reset = command
end

--: OfPijulSquash = { is = "pijul squash", words = List(String), places = List(Place) }
--: extends(OfPijulSquash, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul squash", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulSquash })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "squash" }, list)
	 end
	--: is_function(command.call, { List(OfPijulSquash) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulSquash })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulSquash })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulSquash })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulSquash })
	function command.channel(value) return made({ "--channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfPijulSquash })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfPijulSquash })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfPijulSquash })
	function command.description(value) return made({ "--description", words.text(value) }, {  }) end
	--: is_function(command.description, { String }, { OfPijulSquash })
	function command.author(value) return made({ "--author", words.text(value) }, {  }) end
	--: is_function(command.author, { String }, { OfPijulSquash })
	function command.timestamp(value) return made({ "--timestamp", words.text(value) }, {  }) end
	--: is_function(command.timestamp, { String }, { OfPijulSquash })
	function command.identity(value) return made({ "--identity", words.text(value) }, {  }) end
	--: is_function(command.identity, { String }, { OfPijulSquash })
	function command.remote(value) if value then return made({ "--remote", words.text(value) }, {  }) end return made({ "--remote" }, {}) end
	--: is_function(command.remote, { Optional(String) }, { OfPijulSquash })
	function command.remote_channel(value) return made({ "--remote-channel", words.text(value) }, {  }) end
	--: is_function(command.remote_channel, { String }, { OfPijulSquash })
	function command.k() return made({ "-k" }, {}) end
	--: is_function(command.k, {  }, { OfPijulSquash })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulSquash })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulSquash })
	M.squash = command
end

--: OfPijulStatus = { is = "pijul status", words = List(String), places = List(Place) }
--: extends(OfPijulStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul status", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulStatus })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "status" }, list)
	 end
	--: is_function(command.call, { List(OfPijulStatus) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulStatus })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulStatus })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulStatus })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulStatus })
	function command.channel(value) return made({ "--channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfPijulStatus })
	function command.output_format(value) return made({ "--output-format", value }, {  }) end
	--: is_function(command.output_format, { OneOf("plaintext", "json") }, { OfPijulStatus })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulStatus })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulStatus })
	M.status = command
end

--: OfPijulUnrecord = { is = "pijul unrecord", words = List(String), places = List(Place) }
--: extends(OfPijulUnrecord, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pijul unrecord", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPijulUnrecord })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pijul", { "unrecord" }, list)
	 end
	--: is_function(command.call, { List(OfPijulUnrecord) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPijulUnrecord })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPijulUnrecord })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPijulUnrecord })
	function command.repository(value) return made({ "--repository", value.path }, { value }) end
	--: is_function(command.repository, { Place }, { OfPijulUnrecord })
	function command.channel(value) return made({ "--channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfPijulUnrecord })
	function command.reset() return made({ "--reset" }, {}) end
	--: is_function(command.reset, {  }, { OfPijulUnrecord })
	function command.show_changes(value) return made({ "--show-changes", words.number(value) }, {  }) end
	--: is_function(command.show_changes, { Number }, { OfPijulUnrecord })
	function command.config(value) return made({ "--config", words.text(value) }, {  }) end
	--: is_function(command.config, { String }, { OfPijulUnrecord })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPijulUnrecord })
	M.unrecord = command
end

return M
