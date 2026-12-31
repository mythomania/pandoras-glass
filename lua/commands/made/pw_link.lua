-- Made by lua/commands/from_manuals/write_lua.lua from pw-link.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfPwLink = { is = "pw-link", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfPwLink, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfPwLink)
		return { is = "pw-link", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfPwLink))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("pw-link", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfPwLink)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfPwLink)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfPwLink)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfPwLink)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfPwLink)
		return made({ "--version" }, {})
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfPwLink)
		return made({ "--remote=" .. words.checked_text(value) }, {  })
	end
	function command.output()
		--: returns(OfPwLink)
		return made({ "--output" }, {})
	end
	function command.input()
		--: returns(OfPwLink)
		return made({ "--input" }, {})
	end
	function command.links()
		--: returns(OfPwLink)
		return made({ "--links" }, {})
	end
	function command.latency()
		--: returns(OfPwLink)
		return made({ "--latency" }, {})
	end
	function command.monitor()
		--: returns(OfPwLink)
		return made({ "--monitor" }, {})
	end
	function command.id()
		--: returns(OfPwLink)
		return made({ "--id" }, {})
	end
	function command.verbose()
		--: returns(OfPwLink)
		return made({ "--verbose" }, {})
	end
	function command.linger()
		--: returns(OfPwLink)
		return made({ "--linger" }, {})
	end
	function command.passive()
		--: returns(OfPwLink)
		return made({ "--passive" }, {})
	end
	function command.props(value)
		--: is(value, String)
		--: returns(OfPwLink)
		return made({ "--props=" .. words.checked_text(value) }, {  })
	end
	function command.wait()
		--: returns(OfPwLink)
		return made({ "--wait" }, {})
	end
	function command.disconnect()
		--: returns(OfPwLink)
		return made({ "--disconnect" }, {})
	end
	M.itself = command
end

return M
