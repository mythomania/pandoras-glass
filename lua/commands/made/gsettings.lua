-- Made by lua/commands/from_manuals/write_lua.lua from gsettings.1. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfGsettings = { is = "gsettings", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGsettings, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGsettings)
		return { is = "gsettings", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGsettings))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gsettings", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGsettings)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGsettings)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGsettings)
		return made({ words.checked_text(value) }, {})
	end
	function command.print_paths()
		--: returns(OfGsettings)
		return made({ "--print-paths" }, {})
	end
	M.itself = command
end

return M
