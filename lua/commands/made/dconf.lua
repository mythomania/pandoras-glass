-- Made by lua/commands/from_manuals/typed.lua from dconf.1. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfDconf = { is = "dconf", words = List(String), places = List(Place) }
--: extends(OfDconf, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "dconf", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDconf })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("dconf", {  }, list)
	 end
	--: is_function(command.call, { List(OfDconf) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDconf })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDconf })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDconf })
	function command.d() return made({ "-d" }, {}) end
	--: is_function(command.d, {  }, { OfDconf })
	function command.f() return made({ "-f" }, {}) end
	--: is_function(command.f, {  }, { OfDconf })
	M.itself = command
end

return M
