-- Made by lua/commands/from_manuals/write_lua.lua from tee.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfTee = { is = "tee", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfTee, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfTee)
		return { is = "tee", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfTee))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("tee", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfTee)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfTee)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfTee)
		return made({ words.checked_text(value) }, {})
	end
	function command.append()
		--: returns(OfTee)
		return made({ "--append" }, {})
	end
	function command.ignore_interrupts()
		--: returns(OfTee)
		return made({ "--ignore-interrupts" }, {})
	end
	function command.p()
		--: returns(OfTee)
		return made({ "-p" }, {})
	end
	function command.output_error(value)
		--: is(value, Optional(String))
		--: returns(OfTee)
		if value then return made({ "--output-error=" .. words.checked_text(value) }, {  }) end return made({ "--output-error" }, {})
	end
	function command.help()
		--: returns(OfTee)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfTee)
		return made({ "--version" }, {})
	end
	M.itself = command
end

return M
