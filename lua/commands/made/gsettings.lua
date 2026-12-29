-- Made by lua/commands/from_manuals/typed.lua from gsettings.1. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfGsettings = { is = "gsettings", words = List(String), places = List(Place) }
--: extends(OfGsettings, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gsettings", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGsettings })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gsettings", {  }, list)
	 end
	--: is_function(command.call, { List(OfGsettings) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGsettings })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGsettings })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGsettings })
	function command.print_paths() return made({ "--print-paths" }, {}) end
	--: is_function(command.print_paths, {  }, { OfGsettings })
	M.itself = command
end

return M
