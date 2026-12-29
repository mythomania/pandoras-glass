-- Made by lua/commands/from_manuals/typed.lua from sv.8. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfSv = { is = "sv", words = List(String), places = List(Place) }
--: extends(OfSv, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sv", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSv })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sv", {  }, list)
	 end
	--: is_function(command.call, { List(OfSv) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSv })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSv })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSv })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfSv })
	function command.w(value) return made({ "-w", words.text(value) }, {  }) end
	--: is_function(command.w, { String }, { OfSv })
	M.itself = command
end

return M
