-- Made by lua/commands/from_manuals/typed.lua from . Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfNixEnv = { is = "nix-env", words = List(String), places = List(Place) }
--: extends(OfNixEnv, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "nix-env", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfNixEnv })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("nix-env", {  }, list)
	 end
	--: is_function(command.call, { List(OfNixEnv) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfNixEnv })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfNixEnv })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfNixEnv })
	function command.profile(value) return made({ "--profile", value.path }, { value }) end
	--: is_function(command.profile, { Place }, { OfNixEnv })
	function command.set(value) return made({ "--set", words.text(value) }, {  }) end
	--: is_function(command.set, { String }, { OfNixEnv })
	function command.list_generations() return made({ "--list-generations" }, {}) end
	--: is_function(command.list_generations, {  }, { OfNixEnv })
	function command.switch_generation(value) return made({ "--switch-generation", words.number(value) }, {  }) end
	--: is_function(command.switch_generation, { Number }, { OfNixEnv })
	M.itself = command
end

return M
