-- Made by lua/commands/from_manuals/write_lua.lua from hunspell.1, hunspell.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfHunspell = { is = "hunspell", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHunspell, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHunspell)
		return { is = "hunspell", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHunspell))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hunspell", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHunspell)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHunspell)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHunspell)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfHunspell)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfHunspell)
		return made({ "--version" }, {})
	end
	function command._1()
		--: returns(OfHunspell)
		return made({ "-1" }, {})
	end
	function command.a()
		--: returns(OfHunspell)
		return made({ "-a" }, {})
	end
	function command.check_apostrophe()
		--: returns(OfHunspell)
		return made({ "--check-apostrophe" }, {})
	end
	function command.check_url()
		--: returns(OfHunspell)
		return made({ "--check-url" }, {})
	end
	function command.D()
		--: returns(OfHunspell)
		return made({ "-D" }, {})
	end
	function command.d(value)
		--: is(value, String)
		--: returns(OfHunspell)
		return made({ "-d", words.checked_text(value) }, {  })
	end
	function command.G()
		--: returns(OfHunspell)
		return made({ "-G" }, {})
	end
	function command.H()
		--: returns(OfHunspell)
		return made({ "-H" }, {})
	end
	function command.help_()
		--: returns(OfHunspell)
		return made({ "--help" }, {})
	end
	function command.i(value)
		--: is(value, String)
		--: returns(OfHunspell)
		return made({ "-i", words.checked_text(value) }, {  })
	end
	function command.L()
		--: returns(OfHunspell)
		return made({ "-L" }, {})
	end
	function command.l()
		--: returns(OfHunspell)
		return made({ "-l" }, {})
	end
	function command.m()
		--: returns(OfHunspell)
		return made({ "-m" }, {})
	end
	function command.n()
		--: returns(OfHunspell)
		return made({ "-n" }, {})
	end
	function command.O()
		--: returns(OfHunspell)
		return made({ "-O" }, {})
	end
	function command.P(value)
		--: is(value, String)
		--: returns(OfHunspell)
		return made({ "-P", words.checked_text(value) }, {  })
	end
	function command.p(value)
		--: is(value, String)
		--: returns(OfHunspell)
		return made({ "-p", words.checked_text(value) }, {  })
	end
	function command.no_default_personal()
		--: returns(OfHunspell)
		return made({ "--no-default-personal" }, {})
	end
	function command.r()
		--: returns(OfHunspell)
		return made({ "-r" }, {})
	end
	function command.s()
		--: returns(OfHunspell)
		return made({ "-s" }, {})
	end
	function command.t()
		--: returns(OfHunspell)
		return made({ "-t" }, {})
	end
	function command.trace()
		--: returns(OfHunspell)
		return made({ "--trace" }, {})
	end
	function command.u()
		--: returns(OfHunspell)
		return made({ "-u" }, {})
	end
	function command.U()
		--: returns(OfHunspell)
		return made({ "-U" }, {})
	end
	function command.u2()
		--: returns(OfHunspell)
		return made({ "-u2" }, {})
	end
	function command.u3()
		--: returns(OfHunspell)
		return made({ "-u3" }, {})
	end
	function command.version_()
		--: returns(OfHunspell)
		return made({ "--version" }, {})
	end
	function command.vv()
		--: returns(OfHunspell)
		return made({ "-vv" }, {})
	end
	function command.w()
		--: returns(OfHunspell)
		return made({ "-w" }, {})
	end
	function command.X()
		--: returns(OfHunspell)
		return made({ "-X" }, {})
	end
	function command.S()
		--: returns(OfHunspell)
		return made({ "-S" }, {})
	end
	M.itself = command
end

return M
