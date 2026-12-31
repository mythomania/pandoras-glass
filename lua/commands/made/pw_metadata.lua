-- Made by lua/commands/from_manuals/write_lua.lua from pw-metadata.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfPwMetadata = { is = "pw-metadata", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPwMetadata, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPwMetadata)
		return { is = "pw-metadata", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPwMetadata))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pw-metadata", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPwMetadata)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPwMetadata)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPwMetadata)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfPwMetadata)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfPwMetadata)
		return made({ "--version" }, {})
	end
	function command.remote()
		--: returns(OfPwMetadata)
		return made({ "--remote" }, {})
	end
	function command.list()
		--: returns(OfPwMetadata)
		return made({ "--list" }, {})
	end
	function command.monitor()
		--: returns(OfPwMetadata)
		return made({ "--monitor" }, {})
	end
	function command.delete()
		--: returns(OfPwMetadata)
		return made({ "--delete" }, {})
	end
	function command.name()
		--: returns(OfPwMetadata)
		return made({ "--name" }, {})
	end
	M.itself = command
end

return M
