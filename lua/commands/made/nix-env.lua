-- Made by lua/commands/from_manuals/write_lua.lua from . Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfNixEnv = { is = "nix-env", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfNixEnv, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfNixEnv)
		return { is = "nix-env", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfNixEnv))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("nix-env", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfNixEnv)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfNixEnv)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfNixEnv)
		return made({ words.checked_text(value) }, {})
	end
	function command.profile(value)
		--: is(value, Place)
		--: returns(OfNixEnv)
		return made({ "--profile", value.path }, { value })
	end
	function command.set(value)
		--: is(value, String)
		--: returns(OfNixEnv)
		return made({ "--set", words.checked_text(value) }, {  })
	end
	function command.list_generations()
		--: returns(OfNixEnv)
		return made({ "--list-generations" }, {})
	end
	function command.switch_generation(value)
		--: is(value, Number)
		--: returns(OfNixEnv)
		return made({ "--switch-generation", words.text_from_number(value) }, {  })
	end
	M.itself = command
end

return M
