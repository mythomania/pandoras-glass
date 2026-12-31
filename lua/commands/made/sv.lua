-- Made by lua/commands/from_manuals/write_lua.lua from sv.8. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfSv = { is = "sv", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSv, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSv)
		return { is = "sv", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSv))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sv", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSv)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSv)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSv)
		return made({ words.checked_text(value) }, {})
	end
	function command.v()
		--: returns(OfSv)
		return made({ "-v" }, {})
	end
	function command.w(value)
		--: is(value, String)
		--: returns(OfSv)
		return made({ "-w", words.checked_text(value) }, {  })
	end
	M.itself = command
end

return M
