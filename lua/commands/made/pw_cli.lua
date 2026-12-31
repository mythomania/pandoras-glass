-- Made by lua/commands/from_manuals/write_lua.lua from pw-cli.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfPwCli = { is = "pw-cli", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPwCli, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPwCli)
		return { is = "pw-cli", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPwCli))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pw-cli", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPwCli)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPwCli)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPwCli)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfPwCli)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfPwCli)
		return made({ "--version" }, {})
	end
	function command.daemon()
		--: returns(OfPwCli)
		return made({ "--daemon" }, {})
	end
	function command.remote()
		--: returns(OfPwCli)
		return made({ "--remote" }, {})
	end
	function command.monitor()
		--: returns(OfPwCli)
		return made({ "--monitor" }, {})
	end
	M.itself = command
end

return M
