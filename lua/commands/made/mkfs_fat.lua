-- Made by lua/commands/from_manuals/write_lua.lua from mkfs.fat.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfMkfsFat = { is = "mkfs.fat", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfMkfsFat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfMkfsFat)
		return { is = "mkfs.fat", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfMkfsFat))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("mkfs.fat", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfMkfsFat)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfMkfsFat)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfMkfsFat)
		return made({ words.checked_text(value) }, {})
	end
	function command.offset(value)
		--: is(value, Number)
		--: returns(OfMkfsFat)
		return made({ "--offset=" .. words.text_from_number(value) }, {  })
	end
	function command.a()
		--: returns(OfMkfsFat)
		return made({ "-a" }, {})
	end
	function command.A()
		--: returns(OfMkfsFat)
		return made({ "-A" }, {})
	end
	function command.b(value)
		--: is(value, String)
		--: returns(OfMkfsFat)
		return made({ "-b", words.checked_text(value) }, {  })
	end
	function command.c()
		--: returns(OfMkfsFat)
		return made({ "-c" }, {})
	end
	function command.C()
		--: returns(OfMkfsFat)
		return made({ "-C" }, {})
	end
	function command.D(value)
		--: is(value, Number)
		--: returns(OfMkfsFat)
		return made({ "-D", words.text_from_number(value) }, {  })
	end
	function command.f(value)
		--: is(value, Number)
		--: returns(OfMkfsFat)
		return made({ "-f", words.text_from_number(value) }, {  })
	end
	function command.F(value)
		--: is(value, String)
		--: returns(OfMkfsFat)
		return made({ "-F", words.checked_text(value) }, {  })
	end
	function command.g(value)
		--: is(value, String)
		--: returns(OfMkfsFat)
		return made({ "-g", words.checked_text(value) }, {  })
	end
	function command.h(value)
		--: is(value, Number)
		--: returns(OfMkfsFat)
		return made({ "-h", words.text_from_number(value) }, {  })
	end
	function command.i(value)
		--: is(value, String)
		--: returns(OfMkfsFat)
		return made({ "-i", words.checked_text(value) }, {  })
	end
	function command.I()
		--: returns(OfMkfsFat)
		return made({ "-I" }, {})
	end
	function command.l(value)
		--: is(value, Place)
		--: returns(OfMkfsFat)
		return made({ "-l", value.path }, { value })
	end
	function command.m(value)
		--: is(value, Place)
		--: returns(OfMkfsFat)
		return made({ "-m", value.path }, { value })
	end
	function command.M(value)
		--: is(value, String)
		--: returns(OfMkfsFat)
		return made({ "-M", words.checked_text(value) }, {  })
	end
	function command.mbr(value)
		--: is(value, Optional(OneOf("y", "n", "a")))
		--: returns(OfMkfsFat)
		if value then return made({ "--mbr=" .. value }, {  }) end return made({ "--mbr" }, {})
	end
	function command.n(value)
		--: is(value, String)
		--: returns(OfMkfsFat)
		return made({ "-n", words.checked_text(value) }, {  })
	end
	function command.codepage(value)
		--: is(value, Number)
		--: returns(OfMkfsFat)
		return made({ "--codepage=" .. words.text_from_number(value) }, {  })
	end
	function command.r(value)
		--: is(value, Number)
		--: returns(OfMkfsFat)
		return made({ "-r", words.text_from_number(value) }, {  })
	end
	function command.R(value)
		--: is(value, Number)
		--: returns(OfMkfsFat)
		return made({ "-R", words.text_from_number(value) }, {  })
	end
	function command.s(value)
		--: is(value, Number)
		--: returns(OfMkfsFat)
		return made({ "-s", words.text_from_number(value) }, {  })
	end
	function command.S(value)
		--: is(value, String)
		--: returns(OfMkfsFat)
		return made({ "-S", words.checked_text(value) }, {  })
	end
	function command.v()
		--: returns(OfMkfsFat)
		return made({ "-v" }, {})
	end
	function command.variant(value)
		--: is(value, String)
		--: returns(OfMkfsFat)
		return made({ "--variant=" .. words.checked_text(value) }, {  })
	end
	function command.invariant()
		--: returns(OfMkfsFat)
		return made({ "--invariant" }, {})
	end
	function command.help()
		--: returns(OfMkfsFat)
		return made({ "--help" }, {})
	end
	M.itself = command
end

return M
