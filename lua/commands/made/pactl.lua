-- Made by lua/commands/from_manuals/typed.lua from pactl.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfPactl = { is = "pactl", words = List(String), places = List(Place) }
--: extends(OfPactl, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pactl", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPactl })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pactl", {  }, list)
	 end
	--: is_function(command.call, { List(OfPactl) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPactl })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPactl })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPactl })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPactl })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfPactl })
	function command.format(value) return made({ "--format=" .. words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfPactl })
	function command.server(value) return made({ "--server=" .. words.text(value) }, {  }) end
	--: is_function(command.server, { String }, { OfPactl })
	function command.client_name(value) return made({ "--client-name=" .. words.text(value) }, {  }) end
	--: is_function(command.client_name, { String }, { OfPactl })
	M.itself = command
end

return M
