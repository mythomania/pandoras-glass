-- Made by lua/commands/from_manuals/typed.lua from mke2fs.8. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfMke2fs = { is = "mke2fs", words = List(String), places = List(Place) }
--: extends(OfMke2fs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "mke2fs", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfMke2fs })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("mke2fs", {  }, list)
	 end
	--: is_function(command.call, { List(OfMke2fs) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfMke2fs })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfMke2fs })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfMke2fs })
	function command.b(value) return made({ "-b", words.text(value) }, {  }) end
	--: is_function(command.b, { String }, { OfMke2fs })
	function command.c() return made({ "-c" }, {}) end
	--: is_function(command.c, {  }, { OfMke2fs })
	function command.C(value) return made({ "-C", words.text(value) }, {  }) end
	--: is_function(command.C, { String }, { OfMke2fs })
	function command.d(value) return made({ "-d", value }, {  }) end
	--: is_function(command.d, { OneOf("root-directory", "tarball", "-") }, { OfMke2fs })
	function command.D() return made({ "-D" }, {}) end
	--: is_function(command.D, {  }, { OfMke2fs })
	function command.e(value) return made({ "-e", words.text(value) }, {  }) end
	--: is_function(command.e, { String }, { OfMke2fs })
	function command.E(value) return made({ "-E", words.text(value) }, {  }) end
	--: is_function(command.E, { String }, { OfMke2fs })
	function command.F() return made({ "-F" }, {}) end
	--: is_function(command.F, {  }, { OfMke2fs })
	function command.g(value) return made({ "-g", words.text(value) }, {  }) end
	--: is_function(command.g, { String }, { OfMke2fs })
	function command.G(value) return made({ "-G", words.text(value) }, {  }) end
	--: is_function(command.G, { String }, { OfMke2fs })
	function command.i(value) return made({ "-i", words.text(value) }, {  }) end
	--: is_function(command.i, { String }, { OfMke2fs })
	function command.I(value) return made({ "-I", words.text(value) }, {  }) end
	--: is_function(command.I, { String }, { OfMke2fs })
	function command.j() return made({ "-j" }, {}) end
	--: is_function(command.j, {  }, { OfMke2fs })
	function command.J(value) return made({ "-J", words.text(value) }, {  }) end
	--: is_function(command.J, { String }, { OfMke2fs })
	function command.l(value) return made({ "-l", value.path }, { value }) end
	--: is_function(command.l, { Place }, { OfMke2fs })
	function command.L(value) return made({ "-L", words.text(value) }, {  }) end
	--: is_function(command.L, { String }, { OfMke2fs })
	function command.m(value) return made({ "-m", words.text(value) }, {  }) end
	--: is_function(command.m, { String }, { OfMke2fs })
	function command.M(value) return made({ "-M", value.path }, { value }) end
	--: is_function(command.M, { Place }, { OfMke2fs })
	function command.n() return made({ "-n" }, {}) end
	--: is_function(command.n, {  }, { OfMke2fs })
	function command.N(value) return made({ "-N", words.text(value) }, {  }) end
	--: is_function(command.N, { String }, { OfMke2fs })
	function command.o(value) return made({ "-o", words.text(value) }, {  }) end
	--: is_function(command.o, { String }, { OfMke2fs })
	function command.O(value) return made({ "-O", words.text(value) }, {  }) end
	--: is_function(command.O, { String }, { OfMke2fs })
	function command.q() return made({ "-q" }, {}) end
	--: is_function(command.q, {  }, { OfMke2fs })
	function command.S() return made({ "-S" }, {}) end
	--: is_function(command.S, {  }, { OfMke2fs })
	function command.t(value) return made({ "-t", words.text(value) }, {  }) end
	--: is_function(command.t, { String }, { OfMke2fs })
	function command.T(value) return made({ "-T", words.text(value) }, {  }) end
	--: is_function(command.T, { String }, { OfMke2fs })
	function command.U(value) return made({ "-U", words.text(value) }, {  }) end
	--: is_function(command.U, { String }, { OfMke2fs })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfMke2fs })
	function command.V() return made({ "-V" }, {}) end
	--: is_function(command.V, {  }, { OfMke2fs })
	function command.z(value) return made({ "-z", value.path }, { value }) end
	--: is_function(command.z, { Place }, { OfMke2fs })
	M.itself = command
end

return M
