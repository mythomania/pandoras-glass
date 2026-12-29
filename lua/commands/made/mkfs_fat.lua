-- Made by lua/commands/from_manuals/typed.lua from mkfs.fat.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfMkfsFat = { is = "mkfs.fat", words = List(String), places = List(Place) }
--: extends(OfMkfsFat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "mkfs.fat", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfMkfsFat })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("mkfs.fat", {  }, list)
	 end
	--: is_function(command.call, { List(OfMkfsFat) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfMkfsFat })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfMkfsFat })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfMkfsFat })
	function command.offset(value) return made({ "--offset=" .. words.number(value) }, {  }) end
	--: is_function(command.offset, { Number }, { OfMkfsFat })
	function command.a() return made({ "-a" }, {}) end
	--: is_function(command.a, {  }, { OfMkfsFat })
	function command.A() return made({ "-A" }, {}) end
	--: is_function(command.A, {  }, { OfMkfsFat })
	function command.b(value) return made({ "-b", words.text(value) }, {  }) end
	--: is_function(command.b, { String }, { OfMkfsFat })
	function command.c() return made({ "-c" }, {}) end
	--: is_function(command.c, {  }, { OfMkfsFat })
	function command.C() return made({ "-C" }, {}) end
	--: is_function(command.C, {  }, { OfMkfsFat })
	function command.D(value) return made({ "-D", words.number(value) }, {  }) end
	--: is_function(command.D, { Number }, { OfMkfsFat })
	function command.f(value) return made({ "-f", words.number(value) }, {  }) end
	--: is_function(command.f, { Number }, { OfMkfsFat })
	function command.F(value) return made({ "-F", words.text(value) }, {  }) end
	--: is_function(command.F, { String }, { OfMkfsFat })
	function command.g(value) return made({ "-g", words.text(value) }, {  }) end
	--: is_function(command.g, { String }, { OfMkfsFat })
	function command.h(value) return made({ "-h", words.number(value) }, {  }) end
	--: is_function(command.h, { Number }, { OfMkfsFat })
	function command.i(value) return made({ "-i", words.text(value) }, {  }) end
	--: is_function(command.i, { String }, { OfMkfsFat })
	function command.I() return made({ "-I" }, {}) end
	--: is_function(command.I, {  }, { OfMkfsFat })
	function command.l(value) return made({ "-l", value.path }, { value }) end
	--: is_function(command.l, { Place }, { OfMkfsFat })
	function command.m(value) return made({ "-m", value.path }, { value }) end
	--: is_function(command.m, { Place }, { OfMkfsFat })
	function command.M(value) return made({ "-M", words.text(value) }, {  }) end
	--: is_function(command.M, { String }, { OfMkfsFat })
	function command.mbr(value) if value then return made({ "--mbr=" .. value }, {  }) end return made({ "--mbr" }, {}) end
	--: is_function(command.mbr, { Optional(OneOf("y", "n", "a")) }, { OfMkfsFat })
	function command.n(value) return made({ "-n", words.text(value) }, {  }) end
	--: is_function(command.n, { String }, { OfMkfsFat })
	function command.codepage(value) return made({ "--codepage=" .. words.number(value) }, {  }) end
	--: is_function(command.codepage, { Number }, { OfMkfsFat })
	function command.r(value) return made({ "-r", words.number(value) }, {  }) end
	--: is_function(command.r, { Number }, { OfMkfsFat })
	function command.R(value) return made({ "-R", words.number(value) }, {  }) end
	--: is_function(command.R, { Number }, { OfMkfsFat })
	function command.s(value) return made({ "-s", words.number(value) }, {  }) end
	--: is_function(command.s, { Number }, { OfMkfsFat })
	function command.S(value) return made({ "-S", words.text(value) }, {  }) end
	--: is_function(command.S, { String }, { OfMkfsFat })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfMkfsFat })
	function command.variant(value) return made({ "--variant=" .. words.text(value) }, {  }) end
	--: is_function(command.variant, { String }, { OfMkfsFat })
	function command.invariant() return made({ "--invariant" }, {}) end
	--: is_function(command.invariant, {  }, { OfMkfsFat })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfMkfsFat })
	M.itself = command
end

return M
