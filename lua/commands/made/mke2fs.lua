-- Made by lua/commands/from_manuals/write_lua.lua from mke2fs.8. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfMke2fs = { is = "mke2fs", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfMke2fs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfMke2fs)
		return { is = "mke2fs", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfMke2fs))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("mke2fs", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfMke2fs)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ words.checked_text(value) }, {})
	end
	function command.b(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-b", words.checked_text(value) }, {  })
	end
	function command.c()
		--: returns(OfMke2fs)
		return made({ "-c" }, {})
	end
	function command.C(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-C", words.checked_text(value) }, {  })
	end
	function command.d(value)
		--: is(value, OneOf("root-directory", "tarball", "-"))
		--: returns(OfMke2fs)
		return made({ "-d", value }, {  })
	end
	function command.D()
		--: returns(OfMke2fs)
		return made({ "-D" }, {})
	end
	function command.e(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-e", words.checked_text(value) }, {  })
	end
	function command.E(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-E", words.checked_text(value) }, {  })
	end
	function command.F()
		--: returns(OfMke2fs)
		return made({ "-F" }, {})
	end
	function command.g(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-g", words.checked_text(value) }, {  })
	end
	function command.G(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-G", words.checked_text(value) }, {  })
	end
	function command.i(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-i", words.checked_text(value) }, {  })
	end
	function command.I(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-I", words.checked_text(value) }, {  })
	end
	function command.j()
		--: returns(OfMke2fs)
		return made({ "-j" }, {})
	end
	function command.J(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-J", words.checked_text(value) }, {  })
	end
	function command.l(value)
		--: is(value, Place)
		--: returns(OfMke2fs)
		return made({ "-l", value.path }, { value })
	end
	function command.L(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-L", words.checked_text(value) }, {  })
	end
	function command.m(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-m", words.checked_text(value) }, {  })
	end
	function command.M(value)
		--: is(value, Place)
		--: returns(OfMke2fs)
		return made({ "-M", value.path }, { value })
	end
	function command.n()
		--: returns(OfMke2fs)
		return made({ "-n" }, {})
	end
	function command.N(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-N", words.checked_text(value) }, {  })
	end
	function command.o(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-o", words.checked_text(value) }, {  })
	end
	function command.O(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-O", words.checked_text(value) }, {  })
	end
	function command.q()
		--: returns(OfMke2fs)
		return made({ "-q" }, {})
	end
	function command.S()
		--: returns(OfMke2fs)
		return made({ "-S" }, {})
	end
	function command.t(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-t", words.checked_text(value) }, {  })
	end
	function command.T(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-T", words.checked_text(value) }, {  })
	end
	function command.U(value)
		--: is(value, String)
		--: returns(OfMke2fs)
		return made({ "-U", words.checked_text(value) }, {  })
	end
	function command.v()
		--: returns(OfMke2fs)
		return made({ "-v" }, {})
	end
	function command.V()
		--: returns(OfMke2fs)
		return made({ "-V" }, {})
	end
	function command.z(value)
		--: is(value, Place)
		--: returns(OfMke2fs)
		return made({ "-z", value.path }, { value })
	end
	M.itself = command
end

return M
