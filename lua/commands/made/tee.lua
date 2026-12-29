-- Made by lua/commands/from_manuals/typed.lua from tee.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfTee = { is = "tee", words = List(String), places = List(Place) }
--: extends(OfTee, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "tee", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfTee })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("tee", {  }, list)
	 end
	--: is_function(command.call, { List(OfTee) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfTee })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfTee })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfTee })
	function command.append() return made({ "--append" }, {}) end
	--: is_function(command.append, {  }, { OfTee })
	function command.ignore_interrupts() return made({ "--ignore-interrupts" }, {}) end
	--: is_function(command.ignore_interrupts, {  }, { OfTee })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfTee })
	function command.output_error(value) if value then return made({ "--output-error=" .. words.text(value) }, {  }) end return made({ "--output-error" }, {}) end
	--: is_function(command.output_error, { Optional(String) }, { OfTee })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfTee })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfTee })
	M.itself = command
end

return M
