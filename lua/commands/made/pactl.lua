-- Made by lua/commands/from_manuals/write_lua.lua from pactl.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfPactl = { is = "pactl", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPactl, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPactl)
		return { is = "pactl", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPactl))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pactl", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPactl)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPactl)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPactl)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfPactl)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfPactl)
		return made({ "--version" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfPactl)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command.server(value)
		--: is(value, String)
		--: returns(OfPactl)
		return made({ "--server=" .. words.checked_text(value) }, {  })
	end
	function command.client_name(value)
		--: is(value, String)
		--: returns(OfPactl)
		return made({ "--client-name=" .. words.checked_text(value) }, {  })
	end
	M.itself = command
end

return M
