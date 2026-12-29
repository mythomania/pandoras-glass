-- Made by lua/commands/from_manuals/typed.lua from pw-metadata.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfPwMetadata = { is = "pw-metadata", words = List(String), places = List(Place) }
--: extends(OfPwMetadata, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pw-metadata", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPwMetadata })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pw-metadata", {  }, list)
	 end
	--: is_function(command.call, { List(OfPwMetadata) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPwMetadata })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPwMetadata })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPwMetadata })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPwMetadata })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfPwMetadata })
	function command.remote() return made({ "--remote" }, {}) end
	--: is_function(command.remote, {  }, { OfPwMetadata })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfPwMetadata })
	function command.monitor() return made({ "--monitor" }, {}) end
	--: is_function(command.monitor, {  }, { OfPwMetadata })
	function command.delete() return made({ "--delete" }, {}) end
	--: is_function(command.delete, {  }, { OfPwMetadata })
	function command.name() return made({ "--name" }, {}) end
	--: is_function(command.name, {  }, { OfPwMetadata })
	M.itself = command
end

return M
