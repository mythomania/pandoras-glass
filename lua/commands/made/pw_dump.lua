-- Made by lua/commands/from_manuals/write_lua.lua from pw-dump.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfPwDump = { is = "pw-dump", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPwDump, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPwDump)
		return { is = "pw-dump", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPwDump))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pw-dump", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPwDump)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPwDump)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPwDump)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfPwDump)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfPwDump)
		return made({ "--version" }, {})
	end
	function command.remote()
		--: returns(OfPwDump)
		return made({ "--remote" }, {})
	end
	function command.monitor()
		--: returns(OfPwDump)
		return made({ "--monitor" }, {})
	end
	function command.no_colors()
		--: returns(OfPwDump)
		return made({ "--no-colors" }, {})
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfPwDump)
		if value then return made({ "--color=" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.raw_()
		--: returns(OfPwDump)
		return made({ "--raw" }, {})
	end
	function command.indent()
		--: returns(OfPwDump)
		return made({ "--indent" }, {})
	end
	function command.spa()
		--: returns(OfPwDump)
		return made({ "--spa" }, {})
	end
	M.itself = command
end

return M
